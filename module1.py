import pandas as pd
import numpy as np
from datetime import datetime, timedelta
import warnings
warnings.filterwarnings('ignore')

np.random.seed(42)

print("=" * 60)
print("CREDIT CARD PORTFOLIO DATA GENERATOR - INDIA")
print("=" * 60)


N_CUSTOMERS = 100000  # Number of customers
N_MONTHS = 24         # Months of history
START_DATE = datetime(2023, 1, 1)
END_DATE = datetime(2024, 12, 31)

print(f"\nGenerating data for {N_CUSTOMERS:,} customers over {N_MONTHS} months...")
print(f"Date range: {START_DATE.date()} to {END_DATE.date()}")
print(f"Currency: Indian Rupees (₹)\n")


print("Step 1/3: Generating customer demographics...")

customers = pd.DataFrame({
    'customer_id': range(1, N_CUSTOMERS + 1)
})

customers['account_open_date'] = [
    START_DATE - timedelta(days=int(x))
    for x in np.random.uniform(0, 730, N_CUSTOMERS)
]

customers['credit_score'] = np.random.normal(720, 90, N_CUSTOMERS)
customers['credit_score'] = customers['credit_score'].clip(300, 900).astype(int)

customers['annual_income'] = np.random.lognormal(13.5, 0.6, N_CUSTOMERS)
customers['annual_income'] = customers['annual_income'].clip(300000, 5000000).astype(int)


customers['annual_income'] = (customers['annual_income'] / 10000).round() * 10000

customers['age'] = np.random.normal(38, 12, N_CUSTOMERS)
customers['age'] = customers['age'].clip(21, 70).astype(int)

customers['state'] = np.random.choice(
    ['Maharashtra', 'Karnataka', 'Delhi', 'Tamil Nadu', 'Gujarat', 'Telangana', 'West Bengal'],
    N_CUSTOMERS,
    p=[0.22, 0.18, 0.15, 0.14, 0.12, 0.10, 0.09]
)

product_prob = np.zeros(N_CUSTOMERS)
product_prob = (
    0.3 * (customers['credit_score'] - 300) / 600 +
    0.7 * (customers['annual_income'] - 300000) / 4700000
)

customers['product_type'] = np.where(
    product_prob > 0.7, 'Platinum',
    np.where(product_prob > 0.4, 'Gold', 'Basic')
)

base_limit = (
    customers['credit_score'] * 400 +              # Credit score component
    customers['annual_income'] * 0.25 +            # Income component
    np.random.normal(0, 20000, N_CUSTOMERS)        # Random variation
)

customers['credit_limit'] = base_limit.clip(25000, 1000000).astype(int)

# realisti)
customers['credit_limit'] = (customers['credit_limit'] / 5000).round() * 5000

print(f"   ✓ Generated {len(customers):,} customer records")
print(f"   ✓ Credit Score range: {customers['credit_score'].min()} - {customers['credit_score'].max()}")
print(f"   ✓ Income range: ₹{customers['annual_income'].min():,} - ₹{customers['annual_income'].max():,}")
print(f"   ✓ Credit Limit range: ₹{customers['credit_limit'].min():,} - ₹{customers['credit_limit'].max():,}")


print("\nStep 2/3: Generating monthly account behavior (this may take 1-2 minutes)...")


date_range = pd.date_range(start=START_DATE, end=END_DATE, freq='MS')

monthly_records = []

for idx, customer in customers.iterrows():

    if (idx + 1) % 10000 == 0:
        print(f"   Processing customer {idx + 1:,} / {N_CUSTOMERS:,}...")

    customer_id = customer['customer_id']
    credit_score = customer['credit_score']
    credit_limit = customer['credit_limit']
    annual_income = customer['annual_income']

    base_pd = 0.15 - (credit_score - 300) / 600 * 0.145

    # Random risk factor
    customer_risk_factor = np.random.uniform(0.5, 1.5)
    customer_pd = base_pd * customer_risk_factor

    will_default = np.random.random() < customer_pd


    if will_default:
        default_month = np.random.choice(range(6, N_MONTHS), p=np.linspace(0.02, 0.08, N_MONTHS - 6) / np.linspace(0.02, 0.08, N_MONTHS - 6).sum())
    else:
        default_month = None


    current_balance = 0
    days_past_due = 0
    has_defaulted = False

    for month_num, snapshot_date in enumerate(date_range):

        # Skip
        if snapshot_date < customer['account_open_date']:
            continue



        if not has_defaulted:

            if will_default and month_num >= default_month - 3:
                # Ramp up utilization before default
                target_utilization = np.random.uniform(0.75, 0.98)
            else:
                # Normal utilization based on credit score
                target_utilization = np.random.beta(2, 3) * (1 - credit_score / 1100)
                target_utilization = np.clip(target_utilization, 0.1, 0.9)

            # Calculate balance
            current_balance = credit_limit * target_utilization

            # Add some month-to-month volatility
            current_balance *= np.random.uniform(0.85, 1.15)
            current_balance = min(current_balance, credit_limit)

        utilization_rate = current_balance / credit_limit if credit_limit > 0 else 0



        min_payment_due = max(500, current_balance * 0.05)  #Indian standard

        if has_defaulted:
            payment_amount = 0
            payment_status = 'Defaulted'
        elif will_default and month_num >= default_month:

            payment_amount = 0
            payment_status = 'Missed'
            days_past_due += 30
            has_defaulted = days_past_due >= 120
        else:

            payment_ratio = np.random.uniform(0.8, 1.0) if credit_score > 750 else np.random.uniform(0.3, 0.7)


            if np.random.random() < 0.02:  # 2% chance
                payment_amount = 0
                payment_status = 'Missed'
                days_past_due += 30
            else:
                payment_amount = min(current_balance * payment_ratio, current_balance)
                payment_status = 'Paid'
                days_past_due = max(0, days_past_due - 30)  # Cure DPD




        transaction_count = int(np.random.poisson(12) * (utilization_rate + 0.5))
        transaction_amount = current_balance * np.random.uniform(0.8, 1.2)


        cash_advance_amount = 0
        if utilization_rate > 0.7 and np.random.random() < 0.05:  # 5% chance
            cash_advance_amount = credit_limit * np.random.uniform(0.05, 0.15)




        apr = 0.42 if credit_score < 650 else (0.36 if credit_score < 750 else 0.30)


        revolving_balance = current_balance if payment_amount < current_balance else 0
        interest_charged = revolving_balance * (apr / 12)


        annual_fee = {'Basic': 0, 'Gold': 1500, 'Platinum': 5000}[customer['product_type']]
        annual_fee_monthly = annual_fee / 12 if month_num % 12 == 0 else 0

        # Late fees (Indian standard)
        late_fees = 750 if payment_status == 'Missed' and not has_defaulted else 0


        default_flag = 1 if has_defaulted else 0

        monthly_records.append({
            'customer_id': customer_id,
            'snapshot_date': snapshot_date.date(),
            'balance': round(current_balance, 2),
            'utilization_rate': round(utilization_rate, 4),
            'payment_amount': round(payment_amount, 2),
            'min_payment_due': round(min_payment_due, 2),
            'payment_status': payment_status,
            'transaction_count': transaction_count,
            'transaction_amount': round(transaction_amount, 2),
            'cash_advance_amount': round(cash_advance_amount, 2),
            'interest_charged': round(interest_charged, 2),
            'annual_fee': round(annual_fee_monthly, 2),
            'late_fees': round(late_fees, 2),
            'days_past_due': days_past_due,
            'default_flag': default_flag
        })

# Convert to DataFrame
account_monthly = pd.DataFrame(monthly_records)

print(f"   ✓ Generated {len(account_monthly):,} monthly snapshots")
print(f"   ✓ Default rate: {account_monthly.groupby('customer_id')['default_flag'].max().mean():.2%}")
print(f"   ✓ Average utilization: {account_monthly['utilization_rate'].mean():.1%}")


print("\nStep 3/3: Saving data to CSV files...")


customers.to_csv('customers.csv', index=False)
print(f"   ✓ Saved customers.csv ({len(customers):,} rows)")

account_monthly.to_csv('account_monthly.csv', index=False)
print(f"   ✓ Saved account_monthly.csv ({len(account_monthly):,} rows)")


# SUMMARY STATISTICS

print("\n" + "=" * 60)
print("DATA GENERATION COMPLETE!")
print("=" * 60)

print("\n📊 SUMMARY STATISTICS:\n")

print("CUSTOMERS:")
print(f"  Total customers: {len(customers):,}")
print(f"  Avg credit score: {customers['credit_score'].mean():.0f}")
print(f"  Avg income: ₹{customers['annual_income'].mean():,.0f}")
print(f"  Avg credit limit: ₹{customers['credit_limit'].mean():,.0f}")

print("\nSTATE DISTRIBUTION:")
print(customers['state'].value_counts())

print("\nPRODUCT MIX:")
print(customers['product_type'].value_counts())

print("\nPORTFOLIO METRICS:")
total_exposure = account_monthly[account_monthly['snapshot_date'] == account_monthly['snapshot_date'].max()]['balance'].sum()
total_revenue = account_monthly['interest_charged'].sum() + account_monthly['annual_fee'].sum() + account_monthly['late_fees'].sum()
default_rate = account_monthly.groupby('customer_id')['default_flag'].max().mean()

print(f"  Total portfolio exposure: ₹{total_exposure:,.0f}")
print(f"  Total revenue (24 months): ₹{total_revenue:,.0f}")
print(f"  Portfolio default rate: {default_rate:.2%}")

print("\nDELINQUENCY BREAKDOWN:")
latest_snapshot = account_monthly[account_monthly['snapshot_date'] == account_monthly['snapshot_date'].max()]
print(f"  Current (0 DPD): {(latest_snapshot['days_past_due'] == 0).sum():,} ({(latest_snapshot['days_past_due'] == 0).mean():.1%})")
print(f"  30 DPD: {((latest_snapshot['days_past_due'] >= 30) & (latest_snapshot['days_past_due'] < 60)).sum():,}")
print(f"  60 DPD: {((latest_snapshot['days_past_due'] >= 60) & (latest_snapshot['days_past_due'] < 90)).sum():,}")
print(f"  90+ DPD: {(latest_snapshot['days_past_due'] >= 90).sum():,}")

print("\n" + "=" * 60)
print("✅ Files ready!")
print("=" * 60)



