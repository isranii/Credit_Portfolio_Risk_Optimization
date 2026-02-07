CREATE DATABASE IF NOT EXISTS credit_portfolio;
USE credit_portfolio;
SHOW DATABASES;

#customers
CREATE TABLE customers (
    customer_id INT PRIMARY KEY,
    account_open_date DATE NOT NULL,
    credit_score INT NOT NULL CHECK (credit_score BETWEEN 300 AND 900),
    annual_income DECIMAL(12,2) NOT NULL,
    age INT NOT NULL CHECK (age BETWEEN 21 AND 70),
    state VARCHAR(50) NOT NULL,
    product_type VARCHAR(20) NOT NULL,
    credit_limit DECIMAL(12,2) NOT NULL,
    INDEX idx_credit_score (credit_score),
    INDEX idx_product_type (product_type),
    INDEX idx_state (state)
) ENGINE=InnoDB;


#account_monthly
CREATE TABLE account_monthly (
    customer_id INT NOT NULL,
    snapshot_date DATE NOT NULL,
    balance DECIMAL(12,2) NOT NULL,
    utilization_rate DECIMAL(6,4) NOT NULL,
    payment_amount DECIMAL(12,2) NOT NULL,
    min_payment_due DECIMAL(12,2) NOT NULL,
    payment_status VARCHAR(20) NOT NULL,
    transaction_count INT NOT NULL,
    transaction_amount DECIMAL(12,2) NOT NULL,
    cash_advance_amount DECIMAL(12,2) NOT NULL,
    interest_charged DECIMAL(12,2) NOT NULL,
    annual_fee DECIMAL(12,2) NOT NULL,
    late_fees DECIMAL(12,2) NOT NULL,
    days_past_due INT NOT NULL,
    default_flag INT NOT NULL CHECK (default_flag IN (0, 1)),
    PRIMARY KEY (customer_id, snapshot_date),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    INDEX idx_snapshot_date (snapshot_date),
    INDEX idx_dpd (days_past_due),
    INDEX idx_default (default_flag),
    INDEX idx_payment_status (payment_status)
) ENGINE=InnoDB;

DESCRIBE customers;
DESCRIBE account_monthly;


#loaded data to account_monthly as big data
SET FOREIGN_KEY_CHECKS = 0;
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/account_monthly.csv'
INTO TABLE account_monthly
FIELDS TERMINATED BY ',' 
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(customer_id, snapshot_date, balance, utilization_rate, payment_amount, 
 min_payment_due, payment_status, transaction_count, transaction_amount, 
 cash_advance_amount, interest_charged, annual_fee, late_fees, 
 days_past_due, default_flag);
SET FOREIGN_KEY_CHECKS = 1;
SELECT COUNT(*) FROM account_monthly;

#confirmation
SELECT * FROM account_monthly 
ORDER BY snapshot_date DESC 
LIMIT 10;

SELECT 
    COUNT(DISTINCT customer_id) as total_customers,
    SUM(balance) as total_balance,
    AVG(utilization_rate) as avg_utilization,
    SUM(default_flag) as defaults
FROM account_monthly 
WHERE snapshot_date = '2024-12-01';


#QUERY 1 VINTAGE ANALYSIS
WITH customer_cohorts AS (
    SELECT 
        customer_id,
        DATE_FORMAT(account_open_date, '%Y-%m') as cohort_month,
        credit_score,
        credit_limit,
        product_type
    FROM customers
),
monthly_performance AS (
    SELECT 
        c.cohort_month,
        DATE_FORMAT(a.snapshot_date, '%Y-%m') as performance_month,
        TIMESTAMPDIFF(MONTH, 
            STR_TO_DATE(CONCAT(c.cohort_month, '-01'), '%Y-%m-%d'),
            a.snapshot_date
        ) as months_on_book,
        COUNT(DISTINCT a.customer_id) as active_customers,
        SUM(a.balance) as total_balance,
        AVG(a.utilization_rate) as avg_utilization,
        SUM(CASE WHEN a.days_past_due >= 90 THEN 1 ELSE 0 END) as defaults_90dpd,
        SUM(a.default_flag) as total_defaults
    FROM customer_cohorts c
    JOIN account_monthly a ON c.customer_id = a.customer_id
    GROUP BY c.cohort_month, performance_month, months_on_book
)
SELECT 
    cohort_month,
    months_on_book,
    active_customers,
    total_balance / 100000 as balance_lakhs,
    ROUND(avg_utilization * 100, 2) as utilization_pct,
    total_defaults,
    ROUND(total_defaults * 100.0 / active_customers, 2) as default_rate_pct
FROM monthly_performance
WHERE months_on_book <= 12  
ORDER BY cohort_month, months_on_book;

#view formation
CREATE VIEW vintage_analysis AS
WITH customer_cohorts AS (
    SELECT 
        customer_id,
        DATE_FORMAT(account_open_date, '%Y-%m') as cohort_month,
        credit_score,
        credit_limit,
        product_type
    FROM customers
),
monthly_performance AS (
    SELECT 
        c.cohort_month,
        DATE_FORMAT(a.snapshot_date, '%Y-%m') as performance_month,
        TIMESTAMPDIFF(MONTH, 
            STR_TO_DATE(CONCAT(c.cohort_month, '-01'), '%Y-%m-%d'),
            a.snapshot_date
        ) as months_on_book,
        COUNT(DISTINCT a.customer_id) as active_customers,
        SUM(a.balance) as total_balance,
        AVG(a.utilization_rate) as avg_utilization,
        SUM(CASE WHEN a.days_past_due >= 90 THEN 1 ELSE 0 END) as defaults_90dpd,
        SUM(a.default_flag) as total_defaults
    FROM customer_cohorts c
    JOIN account_monthly a ON c.customer_id = a.customer_id
    GROUP BY c.cohort_month, performance_month, months_on_book
)
SELECT 
    cohort_month,
    months_on_book,
    active_customers,
    total_balance / 100000 as balance_lakhs,
    ROUND(avg_utilization * 100, 2) as utilization_pct,
    total_defaults,
    ROUND(total_defaults * 100.0 / active_customers, 2) as default_rate_pct
FROM monthly_performance
WHERE months_on_book <= 12
ORDER BY cohort_month, months_on_book;
SELECT * FROM vintage_analysis;


# QUERY 2 Delinquency Roll Rates (bucket movement tracking)
WITH dpd_buckets AS (
    SELECT 
        customer_id,
        snapshot_date,
        days_past_due,
        CASE 
            WHEN days_past_due = 0 THEN 'Current'
            WHEN days_past_due BETWEEN 1 AND 29 THEN '1-29 DPD'
            WHEN days_past_due BETWEEN 30 AND 59 THEN '30-59 DPD'
            WHEN days_past_due BETWEEN 60 AND 89 THEN '60-89 DPD'
            WHEN days_past_due >= 90 THEN '90+ DPD'
        END as dpd_bucket,
        balance,
        utilization_rate
    FROM account_monthly
),
bucket_transitions AS (
    SELECT 
        customer_id,
        snapshot_date,
        dpd_bucket as current_bucket,
        LEAD(dpd_bucket) OVER (
            PARTITION BY customer_id 
            ORDER BY snapshot_date
        ) as next_bucket,
        balance
    FROM dpd_buckets
)
SELECT 
    current_bucket,
    next_bucket,
    COUNT(*) as transition_count,
    SUM(balance) / 100000 as balance_lakhs,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (PARTITION BY current_bucket), 2) as roll_rate_pct
FROM bucket_transitions
WHERE next_bucket IS NOT NULL  -- Last month ko ignore karo
GROUP BY current_bucket, next_bucket
ORDER BY 
    FIELD(current_bucket, 'Current', '1-29 DPD', '30-59 DPD', '60-89 DPD', '90+ DPD'),
    FIELD(next_bucket, 'Current', '1-29 DPD', '30-59 DPD', '60-89 DPD', '90+ DPD');
    
#view formation of bucket movement tracking
CREATE VIEW delinquency_roll_rates AS
WITH dpd_buckets AS (
    SELECT 
        customer_id,
        snapshot_date,
        days_past_due,
        CASE 
            WHEN days_past_due = 0 THEN 'Current'
            WHEN days_past_due BETWEEN 1 AND 29 THEN '1-29 DPD'
            WHEN days_past_due BETWEEN 30 AND 59 THEN '30-59 DPD'
            WHEN days_past_due BETWEEN 60 AND 89 THEN '60-89 DPD'
            WHEN days_past_due >= 90 THEN '90+ DPD'
        END as dpd_bucket,
        balance
    FROM account_monthly
),
bucket_transitions AS (
    SELECT 
        customer_id,
        snapshot_date,
        dpd_bucket as current_bucket,
        LEAD(dpd_bucket) OVER (PARTITION BY customer_id ORDER BY snapshot_date) as next_bucket,
        balance
    FROM dpd_buckets
)
SELECT 
    current_bucket,
    next_bucket,
    COUNT(*) as transition_count,
    SUM(balance) / 100000 as balance_lakhs,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (PARTITION BY current_bucket), 2) as roll_rate_pct
FROM bucket_transitions
WHERE next_bucket IS NOT NULL
GROUP BY current_bucket, next_bucket;

#QUERY 3 risk based customer segmentation
WITH customer_metrics AS (
    SELECT 
        c.customer_id,
        c.credit_score,
        c.annual_income,
        c.credit_limit,
        c.product_type,
        c.state,
        -- Behavioral metrics (last 6 months)
        AVG(a.utilization_rate) as avg_utilization,
        AVG(a.days_past_due) as avg_dpd,
        MAX(a.days_past_due) as max_dpd,
        COUNT(CASE WHEN a.payment_status = 'Missed' THEN 1 END) as missed_payments,
        SUM(a.interest_charged + a.annual_fee + a.late_fees) as total_revenue,
        AVG(a.balance) as avg_balance,
        MAX(a.default_flag) as ever_defaulted
    FROM customers c
    LEFT JOIN account_monthly a ON c.customer_id = a.customer_id
    WHERE a.snapshot_date >= DATE_SUB('2024-12-31', INTERVAL 6 MONTH)
    GROUP BY c.customer_id, c.credit_score, c.annual_income, 
             c.credit_limit, c.product_type, c.state
),

risk_scores AS (
    -- Risk score calculate kara (weighted formula)
    SELECT 
        *,
        -- Risk Score Formula (0-100, higher = riskier)
        LEAST(100, GREATEST(0,
            (100 - credit_score/9) * 0.3 +                    -- Credit score component (30%)
            (avg_utilization * 100) * 0.25 +                  -- Utilization component (25%)
            (avg_dpd) * 0.25 +                                -- DPD component (25%)
            (missed_payments * 5) * 0.15 +                    -- Missed payments (15%)
            (ever_defaulted * 50) * 0.05                      -- Default history (5%)
        )) as risk_score,
        
        -- Revenue per customer (profitability)
        total_revenue as revenue
    FROM customer_metrics
),

segmentation AS (
    #NTILE use karke segments banao
    SELECT 
        customer_id,
        credit_score,
        annual_income / 100000 as income_lakhs,
        credit_limit / 100000 as limit_lakhs,
        product_type,
        state,
        ROUND(avg_utilization * 100, 2) as utilization_pct,
        ROUND(avg_dpd, 1) as avg_dpd,
        missed_payments,
        revenue / 1000 as revenue_thousands,
        ROUND(risk_score, 2) as risk_score,
        
        -- Risk segments (5 buckets using NTILE)
        CASE NTILE(5) OVER (ORDER BY risk_score DESC)
            WHEN 1 THEN 'Very High Risk'
            WHEN 2 THEN 'High Risk'
            WHEN 3 THEN 'Medium Risk'
            WHEN 4 THEN 'Low Risk'
            WHEN 5 THEN 'Very Low Risk'
        END as risk_segment,
        
        -- Value segments (4 buckets using NTILE)
        CASE NTILE(4) OVER (ORDER BY revenue DESC)
            WHEN 1 THEN 'High Value'
            WHEN 2 THEN 'Medium Value'
            WHEN 3 THEN 'Low Value'
            WHEN 4 THEN 'Very Low Value'
        END as value_segment
        
    FROM risk_scores
)
SELECT 
    risk_segment,
    value_segment,
    COUNT(*) as customer_count,
    ROUND(AVG(risk_score), 2) as avg_risk_score,
    ROUND(AVG(revenue_thousands), 2) as avg_revenue_k,
    ROUND(AVG(credit_score), 0) as avg_credit_score,
    ROUND(AVG(utilization_pct), 2) as avg_utilization,
    SUM(CASE WHEN missed_payments > 0 THEN 1 ELSE 0 END) as customers_with_missed_pmts
FROM segmentation
GROUP BY risk_segment, value_segment
ORDER BY 
    FIELD(risk_segment, 'Very High Risk', 'High Risk', 'Medium Risk', 'Low Risk', 'Very Low Risk'),
    FIELD(value_segment, 'High Value', 'Medium Value', 'Low Value', 'Very Low Value');
    
#view formation
CREATE VIEW customer_segmentation AS
WITH customer_metrics AS (
    SELECT 
        c.customer_id,
        c.credit_score,
        c.annual_income,
        c.credit_limit,
        c.product_type,
        c.state,
        AVG(a.utilization_rate) as avg_utilization,
        AVG(a.days_past_due) as avg_dpd,
        MAX(a.days_past_due) as max_dpd,
        COUNT(CASE WHEN a.payment_status = 'Missed' THEN 1 END) as missed_payments,
        SUM(a.interest_charged + a.annual_fee + a.late_fees) as total_revenue,
        AVG(a.balance) as avg_balance,
        MAX(a.default_flag) as ever_defaulted
    FROM customers c
    LEFT JOIN account_monthly a ON c.customer_id = a.customer_id
    WHERE a.snapshot_date >= DATE_SUB('2024-12-31', INTERVAL 6 MONTH)
    GROUP BY c.customer_id, c.credit_score, c.annual_income, 
             c.credit_limit, c.product_type, c.state
),
risk_scores AS (
    SELECT 
        *,
        LEAST(100, GREATEST(0,
            (100 - credit_score/9) * 0.3 +
            (avg_utilization * 100) * 0.25 +
            (avg_dpd) * 0.25 +
            (missed_payments * 5) * 0.15 +
            (ever_defaulted * 50) * 0.05
        )) as risk_score,
        total_revenue as revenue
    FROM customer_metrics
)
SELECT 
    customer_id,
    credit_score,
    annual_income / 100000 as income_lakhs,
    credit_limit / 100000 as limit_lakhs,
    product_type,
    state,
    ROUND(avg_utilization * 100, 2) as utilization_pct,
    ROUND(avg_dpd, 1) as avg_dpd,
    missed_payments,
    revenue / 1000 as revenue_thousands,
    ROUND(risk_score, 2) as risk_score,
    CASE NTILE(5) OVER (ORDER BY risk_score DESC)
        WHEN 1 THEN 'Very High Risk'
        WHEN 2 THEN 'High Risk'
        WHEN 3 THEN 'Medium Risk'
        WHEN 4 THEN 'Low Risk'
        WHEN 5 THEN 'Very Low Risk'
    END as risk_segment,
    CASE NTILE(4) OVER (ORDER BY revenue DESC)
        WHEN 1 THEN 'High Value'
        WHEN 2 THEN 'Medium Value'
        WHEN 3 THEN 'Low Value'
        WHEN 4 THEN 'Very Low Value'
    END as value_segment
FROM risk_scores;



#QUERY 4 EXPECTED CREDIT LOSS
WITH customer_exposure AS (
    #Latest exposure per customer
    SELECT 
        c.customer_id,
        c.credit_score,
        c.product_type,
        c.credit_limit,
        a.balance as current_balance,
        a.days_past_due,
        a.utilization_rate,
        a.default_flag,
        -- Months since account opening
        TIMESTAMPDIFF(MONTH, c.account_open_date, a.snapshot_date) as account_age_months
    FROM customers c
    JOIN account_monthly a ON c.customer_id = a.customer_id
    WHERE a.snapshot_date = '2024-12-01'  -- Latest snapshot
),

pd_calculation AS (
    #Probability of Default (PD) calculate karo
    SELECT 
        customer_id,
        credit_score,
        product_type,
        current_balance,
        days_past_due,
        account_age_months,
        utilization_rate,
        
        -- PD Formula (credit score based with adjustments)
        CASE 
            WHEN days_past_due >= 90 THEN 1.00  -- Already defaulted = 100% PD
            WHEN days_past_due >= 60 THEN 0.75  -- 60-89 DPD = 75% PD
            WHEN days_past_due >= 30 THEN 0.35  -- 30-59 DPD = 35% PD
            ELSE 
                -- Normal customers: PD from credit score
                LEAST(0.25, GREATEST(0.001,
                    0.25 - ((credit_score - 300) / 600 * 0.24) +  -- Base from score
                    (utilization_rate * 0.05) +                    -- Utilization adjustment
                    (CASE WHEN account_age_months < 6 THEN 0.03 ELSE 0 END)  -- New account risk
                ))
        END as probability_of_default,
        
        -- Loss Given Default (LGD) - industry standard 45%
        0.45 as loss_given_default,
        
        -- Exposure at Default (EAD)
        current_balance as exposure_at_default
        
    FROM customer_exposure
),

ecl_compute AS (
    #Expected Credit Loss = PD × LGD × EAD
    SELECT 
        customer_id,
        credit_score,
        product_type,
        exposure_at_default / 100000 as exposure_lakhs,
        ROUND(probability_of_default * 100, 2) as pd_percent,
        ROUND(loss_given_default * 100, 2) as lgd_percent,
        exposure_at_default,
        
        -- ECL calculation
        ROUND(probability_of_default * loss_given_default * exposure_at_default, 2) as expected_loss,
        
        -- Risk rating based on PD
        CASE 
            WHEN probability_of_default >= 0.50 THEN 'Default'
            WHEN probability_of_default >= 0.20 THEN 'High Risk'
            WHEN probability_of_default >= 0.10 THEN 'Medium Risk'
            WHEN probability_of_default >= 0.05 THEN 'Low Risk'
            ELSE 'Very Low Risk'
        END as risk_rating
        
    FROM pd_calculation
)

#ECL summary
SELECT 
    risk_rating,
    product_type,
    COUNT(*) as customer_count,
    SUM(exposure_lakhs) as total_exposure_lakhs,
    ROUND(AVG(pd_percent), 2) as avg_pd_percent,
    SUM(expected_loss) / 100000 as total_ecl_lakhs,
    ROUND(SUM(expected_loss) / SUM(exposure_at_default) * 100, 2) as ecl_rate_percent
FROM ecl_compute
GROUP BY risk_rating, product_type
ORDER BY 
    FIELD(risk_rating, 'Default', 'High Risk', 'Medium Risk', 'Low Risk', 'Very Low Risk'),
    product_type;
    
#QUERY 5 - TO PREDICT RISKY CUSTOMERS OF NEXT MONTH MOST IMPORTANTTTT
WITH recent_behavior AS (
    # Last 3 months ka behavior track karo
    SELECT 
        customer_id,
        -- Utilization trend (increasing = risky)
        AVG(utilization_rate) as avg_utilization_3m,
        MAX(utilization_rate) - MIN(utilization_rate) as utilization_change,
        
        -- Payment behavior
        SUM(CASE WHEN payment_status = 'Missed' THEN 1 ELSE 0 END) as missed_payments_3m,
        MAX(days_past_due) as max_dpd_3m,
        
        -- Transaction behavior
        AVG(transaction_count) as avg_transactions_3m,
        SUM(cash_advance_amount) as total_cash_advance_3m,
        
        -- Balance trend
        (MAX(CASE WHEN snapshot_date = '2024-12-01' THEN balance END) - 
         MAX(CASE WHEN snapshot_date = '2024-10-01' THEN balance END)) as balance_increase
        
    FROM account_monthly
    WHERE snapshot_date >= '2024-10-01'  -- Last 3 months
    GROUP BY customer_id
),

customer_profile AS (
    # Customer static info add karo
    SELECT 
        c.customer_id,
        c.credit_score,
        c.annual_income,
        c.credit_limit,
        c.product_type,
        c.state,
        TIMESTAMPDIFF(MONTH, c.account_open_date, '2024-12-01') as account_age_months,
        
        -- Latest snapshot data
        a.balance as current_balance,
        a.days_past_due as current_dpd,
        a.utilization_rate as current_utilization
        
    FROM customers c
    JOIN account_monthly a ON c.customer_id = a.customer_id
    WHERE a.snapshot_date = '2024-12-01'
),

risk_signals AS (
    #Warning signals identify karo
    SELECT 
        p.customer_id,
        p.credit_score,
        p.product_type,
        p.current_balance / 100000 as balance_lakhs,
        ROUND(p.current_utilization * 100, 2) as utilization_pct,
        p.current_dpd,
        
        -- Warning signals (binary flags)
        CASE WHEN r.avg_utilization_3m > 0.75 THEN 1 ELSE 0 END as signal_high_utilization,
        CASE WHEN r.utilization_change > 0.30 THEN 1 ELSE 0 END as signal_utilization_spike,
        CASE WHEN r.missed_payments_3m >= 1 THEN 1 ELSE 0 END as signal_missed_payment,
        CASE WHEN r.max_dpd_3m > 0 THEN 1 ELSE 0 END as signal_delinquency,
        CASE WHEN r.total_cash_advance_3m > 0 THEN 1 ELSE 0 END as signal_cash_advance,
        CASE WHEN r.balance_increase > p.credit_limit * 0.20 THEN 1 ELSE 0 END as signal_balance_jump,
        CASE WHEN p.credit_score < 650 THEN 1 ELSE 0 END as signal_low_credit_score,
        CASE WHEN p.account_age_months < 6 THEN 1 ELSE 0 END as signal_new_account,
        
        -- Total warning score (0-8)
        (CASE WHEN r.avg_utilization_3m > 0.75 THEN 1 ELSE 0 END +
         CASE WHEN r.utilization_change > 0.30 THEN 1 ELSE 0 END +
         CASE WHEN r.missed_payments_3m >= 1 THEN 1 ELSE 0 END +
         CASE WHEN r.max_dpd_3m > 0 THEN 1 ELSE 0 END +
         CASE WHEN r.total_cash_advance_3m > 0 THEN 1 ELSE 0 END +
         CASE WHEN r.balance_increase > p.credit_limit * 0.20 THEN 1 ELSE 0 END +
         CASE WHEN p.credit_score < 650 THEN 1 ELSE 0 END +
         CASE WHEN p.account_age_months < 6 THEN 1 ELSE 0 END) as total_warning_signals
        
    FROM customer_profile p
    JOIN recent_behavior r ON p.customer_id = r.customer_id
)
SELECT 
    CASE 
        WHEN total_warning_signals >= 5 THEN 'Critical - Immediate Action'
        WHEN total_warning_signals >= 3 THEN 'High Priority - Monitor Closely'
        WHEN total_warning_signals >= 2 THEN 'Medium Priority - Watch List'
        ELSE 'Low Priority - Routine Monitoring'
    END as risk_priority,
    
    COUNT(*) as customer_count,
    SUM(balance_lakhs) as total_exposure_lakhs,
    ROUND(AVG(credit_score), 0) as avg_credit_score,
    ROUND(AVG(utilization_pct), 2) as avg_utilization,
    
    -- Warning signal breakdown
    SUM(signal_high_utilization) as customers_high_util,
    SUM(signal_missed_payment) as customers_missed_pmt,
    SUM(signal_delinquency) as customers_delinquent,
    SUM(signal_cash_advance) as customers_cash_advance
    
FROM risk_signals
GROUP BY risk_priority
ORDER BY FIELD(risk_priority, 
    'Critical - Immediate Action', 
    'High Priority - Monitor Closely', 
    'Medium Priority - Watch List', 
    'Low Priority - Routine Monitoring');
    
#VIEW FORMATION
CREATE VIEW early_warning_system AS
WITH recent_behavior AS (
    SELECT 
        customer_id,
        AVG(utilization_rate) as avg_utilization_3m,
        MAX(utilization_rate) - MIN(utilization_rate) as utilization_change,
        SUM(CASE WHEN payment_status = 'Missed' THEN 1 ELSE 0 END) as missed_payments_3m,
        MAX(days_past_due) as max_dpd_3m,
        AVG(transaction_count) as avg_transactions_3m,
        SUM(cash_advance_amount) as total_cash_advance_3m,
        (MAX(CASE WHEN snapshot_date = '2024-12-01' THEN balance END) - 
         MAX(CASE WHEN snapshot_date = '2024-10-01' THEN balance END)) as balance_increase
    FROM account_monthly
    WHERE snapshot_date >= '2024-10-01'
    GROUP BY customer_id
),
customer_profile AS (
    SELECT 
        c.customer_id,
        c.credit_score,
        c.annual_income,
        c.credit_limit,
        c.product_type,
        c.state,
        TIMESTAMPDIFF(MONTH, c.account_open_date, '2024-12-01') as account_age_months,
        a.balance as current_balance,
        a.days_past_due as current_dpd,
        a.utilization_rate as current_utilization
    FROM customers c
    JOIN account_monthly a ON c.customer_id = a.customer_id
    WHERE a.snapshot_date = '2024-12-01'
),
risk_signals AS (
    SELECT 
        p.customer_id,
        p.credit_score,
        p.product_type,
        p.current_balance / 100000 as balance_lakhs,
        ROUND(p.current_utilization * 100, 2) as utilization_pct,
        p.current_dpd,
        (CASE WHEN r.avg_utilization_3m > 0.75 THEN 1 ELSE 0 END +
         CASE WHEN r.utilization_change > 0.30 THEN 1 ELSE 0 END +
         CASE WHEN r.missed_payments_3m >= 1 THEN 1 ELSE 0 END +
         CASE WHEN r.max_dpd_3m > 0 THEN 1 ELSE 0 END +
         CASE WHEN r.total_cash_advance_3m > 0 THEN 1 ELSE 0 END +
         CASE WHEN r.balance_increase > p.credit_limit * 0.20 THEN 1 ELSE 0 END +
         CASE WHEN p.credit_score < 650 THEN 1 ELSE 0 END +
         CASE WHEN p.account_age_months < 6 THEN 1 ELSE 0 END) as total_warning_signals
    FROM customer_profile p
    JOIN recent_behavior r ON p.customer_id = r.customer_id
)
SELECT 
    customer_id,
    credit_score,
    product_type,
    balance_lakhs,
    utilization_pct,
    current_dpd,
    total_warning_signals,
    CASE 
        WHEN total_warning_signals >= 5 THEN 'Critical - Immediate Action'
        WHEN total_warning_signals >= 3 THEN 'High Priority - Monitor Closely'
        WHEN total_warning_signals >= 2 THEN 'Medium Priority - Watch List'
        ELSE 'Low Priority - Routine Monitoring'
    END as risk_priority
FROM risk_signals;
#doneeeeee
