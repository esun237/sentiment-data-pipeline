## Architecture ##
1. Raw S3 Bucket
Upload raw JSON files containing feedback entries.

2. AWS Lambda (Python)
Triggered by new objects in the raw bucket.
Uses Amazon Comprehend to detect sentiment for each feedback entry.
Cleans text (removes newlines) and rounds sentiment scores.
Writes results into the processed S3 bucket in NDJSON format.

3. Processed S3 Bucket
Stores results in processed/feedback.json.

4. Amazon Athena
Reads processed results using the JsonSerDe.
Runs queries for sentiment counts, averages, and most negative reviews.



## Deployment Steps ##
1. Prerequisites
AWS account with IAM permissions for S3, Lambda, Comprehend, and Athena.
AWS CLI installed and configured.
AWS SAM CLI installed.
Python 3.12 installed.

2. Clone the Repository
git clone https://github.com/<your-username>/sentiment-pipeline.git
cd sentiment-pipeline

3. Build and Deploy the SAM Application
sam build
sam deploy --guided

During the guided deploy:
Stack Name: sentiment-pipeline
AWS Region: (choose your region, e.g., ap-southeast-2)
Allow SAM CLI IAM role creation: Y
Disable rollback: N
Save arguments to configuration file: Y


This will create:
RawBucket (upload source)
ProcessedBucket (analysis results)
Lambda Function (SentimentFunction)


4. Upload Feedback Data
Prepare a feedback.json file like this:
[
  { "text": "The app is super easy to use and I love it!" },
  { "text": "Terrible customer service, I’m really disappointed." },
  { "text": "The product is okay, nothing special." }
]

Upload to the raw bucket:
aws s3 cp feedback.json s3://<RawBucketName>/

The Lambda will automatically process it and write results into:
s3://<ProcessedBucketName>/processed/feedback.json


5. Setup Athena
Run the helper script to create an Athena database, table, and default queries:
./setup_athena.sh

This will:
Create results bucket: athena-query-results-<username>
Create Athena DB: sentimentdb
Create table: feedback (reading from processed bucket)


Run test queries for:
Sentiment counts
Average sentiment scores


6. Query Results
Example Athena query to count sentiments:
SELECT sentiment, COUNT(*) AS total
FROM feedback
GROUP BY sentiment;

Example to see top 5 most negative reviews:
SELECT text, scores['Negative'] AS negative_score
FROM feedback
ORDER BY negative_score DESC
LIMIT 5;

Results are saved in your Athena results bucket, e.g.:
s3://athena-query-results-<username>/<execution-id>.csv


## Cleanup ##
To delete all resources:
aws cloudformation delete-stack --stack-name sentiment-pipeline

Also empty S3 buckets manually before deletion.

Example Output:
Sentiment    Total
POSITIVE     1
NEGATIVE     1
MIXED        1

Avg_Positive   Avg_Negative   Avg_Neutral   Avg_Mixed
0.3342         0.3352         0.0002        0.3304

Most Negative Reviews:
"Terrible customer service, I’m really disappointed."   0.9999
"The product is okay, nothing special."                0.0056
"The app is super easy to use and I love it!"          0.0000


