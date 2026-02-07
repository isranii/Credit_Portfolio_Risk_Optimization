"""
Credit Portfolio Risk Optimization - Analysis Module
Author: Jahnavi Israni
"""

import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns
from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import classification_report, confusion_matrix, roc_auc_score, roc_curve
from sklearn.preprocessing import StandardScaler
import warnings
warnings.filterwarnings('ignore')

plt.style.use('seaborn-v0_8-darkgrid')
sns.set_palette("husl")

print("=" * 70)
print("CREDIT PORTFOLIO RISK OPTIMIZATION - ANALYSIS")
print("=" * 70)

# Load data
print("\nLoading data...")
customers = pd.read_csv('customers.csv')
account_monthly = pd.read_csv('account_monthly.csv')
print(f"✓ Customers: {len(customers):,} rows")
print(f"✓ Account monthly: {len(account_monthly):,} rows")

# Portfolio summary
print("\n--- PORTFOLIO SUMMARY ---")
print(f"Total Customers: {customers['customer_id'].nunique():,}")
print(f"Average Credit Score: {customers['credit_score'].mean():.0f}")
print(f"Average Income: ₹{customers['annual_income'].mean():,.0f}")
print(f"Average Credit Limit: ₹{customers['credit_limit'].mean():,.0f}")

print("\n--- PRODUCT MIX ---")
print(customers['product_type'].value_counts())

# Latest metrics
latest_snapshot = account_monthly[account_monthly['snapshot_date'] == '2024-12-01']
print("\n--- LATEST METRICS (Dec 2024) ---")
print(f"Total Balance: ₹{latest_snapshot['balance'].sum():,.0f}")
print(f"Average Utilization: {latest_snapshot['utilization_rate'].mean():.2%}")
print(f"Defaults: {latest_snapshot['default_flag'].sum():,}")
print(f"Default Rate: {latest_snapshot['default_flag'].mean():.2%}")

# Delinquency breakdown
print("\n--- DELINQUENCY ---")
current = (latest_snapshot['days_past_due'] == 0).sum()
dpd_30 = ((latest_snapshot['days_past_due'] >= 30) & (latest_snapshot['days_past_due'] < 60)).sum()
dpd_60 = ((latest_snapshot['days_past_due'] >= 60) & (latest_snapshot['days_past_due'] < 90)).sum()
dpd_90 = (latest_snapshot['days_past_due'] >= 90).sum()
print(f"Current: {current:,} ({current/len(latest_snapshot):.1%})")
print(f"30-59 DPD: {dpd_30:,}")
print(f"60-89 DPD: {dpd_60:,}")
print(f"90+ DPD: {dpd_90:,}")

# Create visualizations
print("\nCreating charts...")

# Merge data properly
merged = latest_snapshot.merge(customers, on='customer_id', how='left')

fig = plt.figure(figsize=(16, 12))

# Chart 1: Credit Score Distribution
plt.subplot(3, 3, 1)
plt.hist(customers['credit_score'], bins=30, color='skyblue', edgecolor='black')
plt.title('Credit Score Distribution', fontweight='bold')
plt.xlabel('Credit Score')
plt.ylabel('Frequency')
plt.axvline(customers['credit_score'].mean(), color='red', linestyle='--', label=f'Mean: {customers["credit_score"].mean():.0f}')
plt.legend()

# Chart 2: Product Type
plt.subplot(3, 3, 2)
product_counts = customers['product_type'].value_counts()
plt.pie(product_counts, labels=product_counts.index, autopct='%1.1f%%', startangle=90)
plt.title('Product Type Distribution', fontweight='bold')

# Chart 3: State-wise
plt.subplot(3, 3, 3)
state_counts = customers['state'].value_counts()
plt.barh(state_counts.index, state_counts.values, color='coral')
plt.title('State-wise Customers', fontweight='bold')
plt.xlabel('Customers')

# Chart 4: Utilization
plt.subplot(3, 3, 4)
plt.hist(latest_snapshot['utilization_rate'], bins=50, color='lightgreen', edgecolor='black')
plt.title('Utilization Rate', fontweight='bold')
plt.xlabel('Utilization')
plt.ylabel('Frequency')

# Chart 5: Balance by Product
plt.subplot(3, 3, 5)
merged.boxplot(column='balance', by='product_type', ax=plt.gca())
plt.title('Balance by Product Type', fontweight='bold')
plt.suptitle('')
plt.ylabel('Balance (₹)')

# Chart 6: DPD Buckets
plt.subplot(3, 3, 6)
dpd_buckets = ['Current', '30-59', '60-89', '90+']
dpd_counts = [current, dpd_30, dpd_60, dpd_90]
colors = ['green', 'yellow', 'orange', 'red']
plt.bar(dpd_buckets, dpd_counts, color=colors, edgecolor='black')
plt.title('Delinquency Buckets', fontweight='bold')
plt.ylabel('Customers')

# Chart 7: Default by Credit Score
plt.subplot(3, 3, 7)
score_bins = pd.cut(merged['credit_score'], bins=[300, 600, 700, 800, 900])
default_by_score = merged.groupby(score_bins)['default_flag'].mean()
plt.bar(range(len(default_by_score)), default_by_score.values * 100, color='indianred', edgecolor='black')
plt.title('Default Rate by Credit Score', fontweight='bold')
plt.ylabel('Default Rate (%)')
plt.xticks(range(len(default_by_score)), ['300-600', '600-700', '700-800', '800-900'], rotation=45)

# Chart 8: Monthly Balance Trend
plt.subplot(3, 3, 8)
monthly_balance = account_monthly.groupby('snapshot_date')['balance'].sum() / 1e7
monthly_balance.plot(kind='line', color='purple', linewidth=2)
plt.title('Portfolio Balance Trend', fontweight='bold')
plt.ylabel('Balance (₹ Crores)')
plt.grid(True, alpha=0.3)

# Chart 9: Revenue by Product
plt.subplot(3, 3, 9)
revenue_calc = account_monthly.groupby('customer_id')[['interest_charged', 'annual_fee', 'late_fees']].sum()
revenue_calc['total_revenue'] = revenue_calc.sum(axis=1)
revenue_merged = revenue_calc.merge(customers[['customer_id', 'product_type']], on='customer_id')
revenue_by_product = revenue_merged.groupby('product_type')['total_revenue'].sum() / 1e5
plt.bar(revenue_by_product.index, revenue_by_product.values, color='gold', edgecolor='black')
plt.title('Revenue by Product Type', fontweight='bold')
plt.ylabel('Revenue (₹ Lakhs)')

# FIX OVERLAPPING - Extra spacing
fig.subplots_adjust(hspace=0.4, wspace=0.3)
plt.tight_layout(pad=2.0)

plt.savefig('portfolio_dashboard.png', dpi=300, bbox_inches='tight')
print("✓ Saved: portfolio_dashboard.png")
plt.show()

# Machine Learning Model (FIXED - No Data Leakage)
print("\nBuilding ML model (without target leakage)...")

# Historical behavior (3 months before snapshot)
historical = account_monthly[
    (account_monthly['snapshot_date'] >= '2024-09-01') &
    (account_monthly['snapshot_date'] < '2024-12-01')
].groupby('customer_id').agg({
    'utilization_rate': 'mean',
    'payment_status': lambda x: (x == 'Missed').sum(),
    'transaction_count': 'mean',
    'balance': 'mean',
    'cash_advance_amount': 'sum'
}).reset_index()

historical.columns = ['customer_id', 'avg_util_3m', 'missed_pmts_3m',
                      'avg_txn_3m', 'avg_balance_3m', 'cash_adv_3m']

# Target: Default in Dec 2024
target = latest_snapshot[['customer_id', 'default_flag']]

# Merge with customer data
ml_data = customers.merge(historical, on='customer_id', how='inner')
ml_data = ml_data.merge(target, on='customer_id', how='inner')

# Features (NO FUTURE INFORMATION!)
feature_cols = ['credit_score', 'annual_income', 'age', 'credit_limit',
                'avg_util_3m', 'missed_pmts_3m', 'avg_txn_3m',
                'avg_balance_3m', 'cash_adv_3m']

X = ml_data[feature_cols].fillna(0)
y = ml_data['default_flag']

# Split
X_train, X_test, y_train, y_test = train_test_split(
    X, y, test_size=0.3, random_state=42, stratify=y
)

# Scale
scaler = StandardScaler()
X_train_scaled = scaler.fit_transform(X_train)
X_test_scaled = scaler.transform(X_test)

print(f"Training: {len(X_train):,} | Test: {len(X_test):,}")
print(f"Default rate in training: {y_train.mean():.2%}")

# Train with class weights (handle imbalance)
rf_model = RandomForestClassifier(
    n_estimators=100,
    max_depth=10,
    min_samples_split=50,
    class_weight='balanced',
    random_state=42,
    n_jobs=-1
)
rf_model.fit(X_train_scaled, y_train)

# Predict
y_pred = rf_model.predict(X_test_scaled)
y_pred_proba = rf_model.predict_proba(X_test_scaled)[:, 1]

# Evaluate
print("\n--- MODEL PERFORMANCE (REALISTIC) ---")
print(classification_report(y_test, y_pred, target_names=['No Default', 'Default']))

auc_score = roc_auc_score(y_test, y_pred_proba)
print(f"AUC Score: {auc_score:.4f}")

# Feature importance
feature_importance = pd.DataFrame({
    'Feature': feature_cols,
    'Importance': rf_model.feature_importances_
}).sort_values('Importance', ascending=False)

print("\n--- TOP FEATURES ---")
print(feature_importance)

# Visualize results
fig, axes = plt.subplots(1, 2, figsize=(14, 5))

# Confusion Matrix
cm = confusion_matrix(y_test, y_pred)
sns.heatmap(cm, annot=True, fmt='d', cmap='Blues', ax=axes[0])
axes[0].set_title('Confusion Matrix', fontweight='bold')
axes[0].set_xlabel('Predicted')
axes[0].set_ylabel('Actual')

# ROC Curve
fpr, tpr, _ = roc_curve(y_test, y_pred_proba)
axes[1].plot(fpr, tpr, color='darkorange', lw=2, label=f'AUC = {auc_score:.2f}')
axes[1].plot([0, 1], [0, 1], color='navy', lw=2, linestyle='--')
axes[1].set_xlabel('False Positive Rate')
axes[1].set_ylabel('True Positive Rate')
axes[1].set_title('ROC Curve', fontweight='bold')
axes[1].legend()
axes[1].grid(True, alpha=0.3)

plt.tight_layout()
plt.savefig('ml_evaluation.png', dpi=300, bbox_inches='tight')
print("\n✓ Saved: ml_evaluation.png")
plt.show()

# Save results
feature_importance.to_csv('feature_importance.csv', index=False)
predictions = pd.DataFrame({
    'customer_id': ml_data.iloc[X_test.index]['customer_id'].values,
    'actual': y_test.values,
    'predicted': y_pred,
    'probability': y_pred_proba
})
predictions.to_csv('predictions.csv', index=False)

print("\n✅ DONE!")
print("Files: portfolio_dashboard.png, ml_evaluation.png, feature_importance.csv, predictions.csv")