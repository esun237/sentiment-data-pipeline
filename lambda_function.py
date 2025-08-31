import json
import boto3
import os
import tempfile

s3 = boto3.client("s3")
comprehend = boto3.client("comprehend")

OUTPUT_BUCKET = os.environ["OUTPUT_BUCKET"]

def lambda_handler(event, context):
    print("=== EVENT RECEIVED ===")
    print(json.dumps(event))

    # Get the uploaded file details from event
    record = event["Records"][0]
    bucket = record["s3"]["bucket"]["name"]
    key = record["s3"]["object"]["key"]

    print(f"Triggered by file: s3://{bucket}/{key}")

    # Download input file
    tmp_in = tempfile.mktemp()
    tmp_out = tempfile.mktemp()
    try:
        s3.download_file(bucket, key, tmp_in)
    except Exception as e:
        print(f"Failed to download file: {e}")
        raise

    # Read feedback file (JSON array of objects)
    with open(tmp_in, "r", encoding="utf-8") as f:
        feedback = json.load(f)

    results = []
    for idx, item in enumerate(feedback, 1):
        text = item["text"]

        # Clean text: remove newlines and extra spaces
        clean_text = text.replace("\n", " ").strip()

        # Call Comprehend
        response = comprehend.detect_sentiment(Text=clean_text, LanguageCode="en")

        # Round scores to 4 decimal places
        scores = {k: round(v, 4) for k, v in response["SentimentScore"].items()}

        result = {
            "id": idx,
            "text": clean_text,
            "sentiment": response["Sentiment"],
            "scores": scores,
        }
        results.append(result)

    # Write results as NDJSON (1 object per line)
    with open(tmp_out, "w", encoding="utf-8") as f:
        for record in results:
            f.write(json.dumps(record, ensure_ascii=False) + "\n")

    # Upload results to processed bucket
    output_key = "processed/feedback.json"
    s3.upload_file(tmp_out, OUTPUT_BUCKET, output_key)
    print(f"Processed results saved to s3://{OUTPUT_BUCKET}/{output_key}")

    return {
        "statusCode": 200,
        "body": json.dumps({"processed_records": len(results)})
    }


