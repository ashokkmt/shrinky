import json

log_file = "logs/telemetry_2026-06-16T14-27-15.jsonl"
with open(log_file, "r") as f:
    lines = f.readlines()

for line in lines:
    try:
        data = json.loads(line)
        if data.get("event") in ["original_file_stat", "detailed_image_load", "detailed_export_pipeline"]:
            print(f"EVENT: {data.get('event')}")
            for k, v in data.items():
                if k not in ["schema_version", "session_id", "ts", "level", "category", "event"]:
                    print(f"  {k}: {v}")
            print()
    except:
        pass
