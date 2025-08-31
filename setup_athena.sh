#!/bin/bash
set -e

REGION="ap-southeast-2"
RESULTS_BUCKET="athena-query-results-emmasun"
DATABASE="sentimentdb"
TABLE="feedback"
PROCESSED_BUCKET="s3://sentiment-pipeline-v3-processedbucket-2gpotauv9xpt/processed/"
LOCAL_REPORT="sentiment_report.csv"

# Run Athena query and return Exec ID
run_query() {
  local QUERY="$1"
  aws athena start-query-execution \
    --region $REGION \
    --query-string "$QUERY" \
    --query-execution-context Database=$DATABASE \
    --result-configuration OutputLocation="s3://$RESULTS_BUCKET/" \
    --query "QueryExecutionId" --output text
}

# Wait for query completion
wait_for_query() {
  local EXEC_ID="$1"
  STATUS="RUNNING"
  while [ "$STATUS" = "RUNNING" ] || [ "$STATUS" = "QUEUED" ]; do
    sleep 2
    STATUS=$(aws athena get-query-execution \
      --region $REGION \
      --query-execution-id $EXEC_ID \
      --query "QueryExecution.Status.State" --output text)
  done
  if [ "$STATUS" != "SUCCEEDED" ]; then
    echo "Query $EXEC_ID failed ($STATUS)"
    exit 1
  fi
}

# Fetch results as CSV (skip header row)
fetch_csv() {
  local EXEC_ID="$1"
  aws athena get-query-results \
    --region $REGION \
    --query-execution-id $EXEC_ID \
    --query "ResultSet.Rows[*].Data[*].VarCharValue" \
    --output text | tr '\t' ',' | tail -n +2
}

# -----------------------------
# Run queries
# -----------------------------
echo "Generating $LOCAL_REPORT ..."
echo "Sentiment,Total" > $LOCAL_REPORT
Q1=$(run_query "SELECT sentiment, COUNT(*) AS total FROM $TABLE GROUP BY sentiment;")
wait_for_query $Q1
fetch_csv $Q1 >> $LOCAL_REPORT

echo "" >> $LOCAL_REPORT
echo "Avg_Positive,Avg_Negative,Avg_Neutral,Avg_Mixed" >> $LOCAL_REPORT
Q2=$(run_query "SELECT ROUND(AVG(scores.Positive),4) AS avg_positive,
                       ROUND(AVG(scores.Negative),4) AS avg_negative,
                       ROUND(AVG(scores.Neutral),4)  AS avg_neutral,
                       ROUND(AVG(scores.Mixed),4)    AS avg_mixed
                FROM $TABLE;")
wait_for_query $Q2
fetch_csv $Q2 >> $LOCAL_REPORT

echo "" >> $LOCAL_REPORT
echo "Text,Negative_Score" >> $LOCAL_REPORT
Q3=$(run_query "SELECT text, ROUND(scores.Negative,4) AS negative_score
                FROM $TABLE
                ORDER BY scores.Negative DESC
                LIMIT 5;")
wait_for_query $Q3
fetch_csv $Q3 >> $LOCAL_REPORT

echo "Report saved as $LOCAL_REPORT ✅"


