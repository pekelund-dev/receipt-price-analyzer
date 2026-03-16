#!/bin/bash
# Query GCP billing costs from BigQuery
# Usage: ./query_billing_costs.sh [days_ago]
# Example: ./query_billing_costs.sh 1  # Query yesterday's costs

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ID="${PROJECT_ID:-receipt-price-analyzer-473008}"
BILLING_ACCOUNT="${BILLING_ACCOUNT:-01021B-547B18-55D892}"
DATASET="billing_export"
DAYS_AGO="${1:-1}"

# Format billing account ID for table name (replace hyphens with underscores)
BILLING_ACCOUNT_FORMATTED=$(echo "${BILLING_ACCOUNT}" | tr '-' '_')
TABLE="gcp_billing_export_v1_${BILLING_ACCOUNT_FORMATTED}"

echo "Querying billing data for ${DAYS_AGO} day(s) ago..."
echo "Project: ${PROJECT_ID}"
echo "Dataset: ${DATASET}"
echo "Table: ${TABLE}"
echo ""

# Query yesterday's costs by service
bq query --use_legacy_sql=false --format=pretty <<EOF
SELECT 
  service.description AS service,
  ROUND(SUM(cost), 2) AS total_cost_usd,
  COUNT(*) AS num_items
FROM \`${PROJECT_ID}.${DATASET}.${TABLE}\`
WHERE DATE(usage_start_time) = DATE_SUB(CURRENT_DATE(), INTERVAL ${DAYS_AGO} DAY)
  AND cost > 0
GROUP BY service
ORDER BY total_cost_usd DESC
EOF

echo ""
echo "Costs by SKU (top 10):"
bq query --use_legacy_sql=false --format=pretty <<EOF
SELECT 
  service.description AS service,
  sku.description AS sku,
  ROUND(SUM(cost), 4) AS total_cost_usd,
  ROUND(SUM(usage.amount), 2) AS usage_amount,
  usage.unit
FROM \`${PROJECT_ID}.${DATASET}.${TABLE}\`
WHERE DATE(usage_start_time) = DATE_SUB(CURRENT_DATE(), INTERVAL ${DAYS_AGO} DAY)
  AND cost > 0
GROUP BY service, sku, usage.unit
ORDER BY total_cost_usd DESC
LIMIT 10
EOF

echo ""
echo "Total cost for the day:"
bq query --use_legacy_sql=false --format=pretty <<EOF
SELECT 
  DATE(usage_start_time) AS date,
  ROUND(SUM(cost), 2) AS total_cost_usd,
  currency
FROM \`${PROJECT_ID}.${DATASET}.${TABLE}\`
WHERE DATE(usage_start_time) = DATE_SUB(CURRENT_DATE(), INTERVAL ${DAYS_AGO} DAY)
GROUP BY date, currency
EOF

echo ""
echo "Costs by project (if multiple projects):"
bq query --use_legacy_sql=false --format=pretty <<EOF
SELECT 
  project.name AS project_name,
  project.id AS project_id,
  ROUND(SUM(cost), 2) AS total_cost_usd
FROM \`${PROJECT_ID}.${DATASET}.${TABLE}\`
WHERE DATE(usage_start_time) = DATE_SUB(CURRENT_DATE(), INTERVAL ${DAYS_AGO} DAY)
  AND cost > 0
GROUP BY project_name, project_id
ORDER BY total_cost_usd DESC
EOF
