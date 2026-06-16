import json
import sys

def main():
    log_file = "logs/telemetry_2026-06-16T14-27-15.jsonl"
    try:
        with open(log_file, "r") as f:
            lines = f.readlines()
    except FileNotFoundError:
        print("Log file not found.")
        return

    print(f"Total lines in log: {len(lines)}")
    
    events = []
    for line in lines:
        try:
            data = json.loads(line)
            if data.get("event") == "detailed_export_pipeline":
                events.append(data)
            elif data.get("event") == "original_file_stat":
                print(f"ORIGINAL FILE: {data.get('size_kb')} KB")
        except json.JSONDecodeError:
            pass

    print(f"Found {len(events)} detailed_export_pipeline events.")
    print("-" * 120)
    print(f"{'Time':<12} | {'Codec':<8} | {'Qual':<5} | {'Source Dim':<12} | {'Out Dim':<10} | {'Size KB':<8} | {'Crop':<4} | {'Rsz':<4} | {'Rot':<4} | {'Flp':<4} | {'Str':<4}")
    print("-" * 120)
    
    for e in events:
        ts = e.get("ts", "").split("T")[-1][:12]
        codec = e.get("codec_used", "")
        q = e.get("quality_used"); qual = round(q, 1) if q is not None else "N/A"
        src_dim = e.get("source_dimensions", "")
        out_dim = e.get("output_dimensions", "")
        size = e.get("output_size_kb", 0)
        
        c = e.get("apply_crop_ms", 0) > 0
        rs = e.get("apply_resize_ms", 0) > 0
        rt = e.get("apply_rotate_ms", 0) > 0
        f = e.get("apply_flip_ms", 0) > 0
        st = e.get("apply_straighten_ms", 0) > 0
        
        print(f"{ts:<12} | {codec:<8} | {qual:<5} | {src_dim:<12} | {out_dim:<10} | {size:<8} | {c:<4} | {rs:<4} | {rt:<4} | {f:<4} | {st:<4}")

if __name__ == "__main__":
    main()
