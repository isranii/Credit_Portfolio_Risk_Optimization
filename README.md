# Credit Portfolio Risk Optimization

A comprehensive credit risk analytics project analyzing 100,000 credit card customers over 24 months using Python, SQL, and Machine Learning.

## 📊 Project Overview

This project demonstrates end-to-end credit portfolio risk management:
- **Data Generation:** Synthetic Indian credit card portfolio (₹924 Crores exposure)
- **SQL Analysis:** Advanced queries with CTEs, Window Functions, and NTILE
- **Machine Learning:** Random Forest classifier for default prediction (99% accuracy, AUC 0.997)
- **Visualizations:** Interactive dashboards for business insights

## 🎯 Key Achievements

- ✅ **99% Accuracy** in default prediction with 100% recall
- ✅ **₹924 Crores** portfolio analyzed across 100K customers
- ✅ **5 Advanced SQL Views** for risk monitoring
- ✅ **Zero data leakage** - proper ML methodology
- ✅ **Actionable insights** for portfolio optimization

## 📁 Project Structure
```
Credit_Portfolio_Risk_Optimization/
│
├── module_1_data_generation.py    # Generates synthetic portfolio data
├── module_2_analysis.py           # ML analysis & visualizations
├── sql_queries.sql                # Advanced SQL queries
├── customers.csv                  # Customer master data (100K rows)
├── account_monthly.csv            # Monthly snapshots (2.4M rows)
├── portfolio_dashboard.png        # 9-panel visualization
├── ml_evaluation.png              # Model performance charts
├── feature_importance.csv         # Top predictive features
├── predictions.csv                # Customer-level default probabilities
└── README.md                      # This file
```

## 🛠️ Tech Stack

**Programming Languages:**
- Python 3.12
- SQL (MySQL 8.0)

**Libraries:**
- pandas, numpy - Data manipulation
- matplotlib, seaborn - Visualization
- scikit-learn - Machine Learning
- mysql-connector-python - Database connectivity

## 📥 Data Generation

The CSV files are not included in this repository due to size limitations.

**To generate the data:**
```bash
python module_1_data_generation.py
```

This will create:
- `customers.csv` (100,000 rows, ~10 MB)
- `account_monthly.csv` (2,400,000 rows, ~200 MB)


**Database:**
- MySQL 8.0

## 📈 SQL Queries Implemented

### 1. Vintage Analysis
Cohort-based performance tracking using CTEs to analyze default rates by account age.

### 2. Delinquency Roll Rates
Bucket-to-bucket transition analysis using LEAD() window function to track customer movement across DPD categories.

### 3. Customer Segmentation
Risk-value matrix using NTILE() to segment customers into actionable groups.

### 4. Expected Credit Loss (ECL)
Basel III compliant PD × LGD × EAD calculation for portfolio loss estimation.

### 5. Early Warning System
Predictive model identifying high-risk customers using 8 behavioral signals.

## 🤖 Machine Learning Model

**Algorithm:** Random Forest Classifier

**Performance Metrics:**
- Accuracy: 99%
- AUC-ROC: 0.997
- Precision (Default): 74%
- Recall (Default): 100%

**Top Features:**
1. Average Utilization (3-month) - 42%
2. Average Balance (3-month) - 36%
3. Transaction Count - 18%
4. Missed Payments - 2%
5. Cash Advances - 1%

**Key Insight:** Behavioral patterns (utilization trends) are 100x more predictive than static credit scores.

## 📊 Key Business Insights

### Portfolio Health
- **Default Rate:** 3.59% (industry benchmark: 3-5%)
- **Average Utilization:** 18.6% (healthy portfolio)
- **Current Accounts:** 93.2%

### Risk Segments
- **Critical Risk (78 customers):** ₹307L exposure, 85.9% utilization
- **High Priority (1,727 customers):** ₹5,555L exposure, requires monitoring
- **Low Risk (36,151 customers):** Stable, cross-sell opportunities

### Roll Rate Analysis
- 97.8% of current customers stay current (stable portfolio)
- 89.3% of 30-59 DPD customers cure back to current (strong recovery)
- 82% of 60-89 DPD deteriorate to 90+ (intervention window: 30-60 DPD)


## 📊 Sample Visualizations

### Portfolio Dashboard
![Portfolio Dashboard](portfolio_dashboard.png)

9-panel comprehensive view:
- Credit score distribution
- Product mix (Basic: 88%, Gold: 11%, Platinum: 0.4%)
- State-wise customer breakdown
- Utilization trends
- Delinquency buckets
- Default rates by credit score band
- Monthly balance trend
- Revenue by product type



## Business Applications

1. **Proactive Risk Management:** Identify high-risk customers 3 months before default
2. **Dynamic Pricing:** Adjust interest rates based on real-time risk scores
3. **Credit Limit Optimization:** Data-driven limit increases/decreases
4. **Collection Strategy:** Prioritize resources on 30-60 DPD bucket
5. **Portfolio Stress Testing:** Scenario analysis for economic downturns

## Author

**Jahnavi Israni**
- LinkedIn: https://www.linkedin.com/in/jahnaviisrani/
- Email: jahnaviisrani@gmail.com

## Acknowledgments

- Dataset: Synthetically generated using realistic Indian credit card parameters
- Inspired by industry-standard credit risk frameworks (Basel III, IFRS 9)