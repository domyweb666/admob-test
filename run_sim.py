# 在 iPhone 模擬器依序跑三種測試廣告，截圖並嘗試關掉。用法：run_sim.py app路徑 bundle_id
import json, os, subprocess, sys, time
APP, BID = sys.argv[1:3]
os.makedirs("shots", exist_ok=True)
run = lambda *a, **k: subprocess.run(a, capture_output=True, text=True, **k)
devs = json.loads(run("xcrun", "simctl", "list", "devices", "available", "-j").stdout)["devices"]
udid = next(d["udid"] for rt in sorted(devs, reverse=True) if "iOS" in rt for d in devs[rt] if d["name"].startswith("iPhone"))
run("xcrun", "simctl", "boot", udid); run("xcrun", "simctl", "bootstatus", udid, "-b", timeout=600)
p = run("xcrun", "simctl", "install", udid, APP); print("install", p.returncode, p.stderr[-500:])
bad = []

def wait(log, word, sec, each=None):
    end = time.time() + sec
    while time.time() < end:
        if word in open(log, encoding="utf-8", errors="ignore").read(): return True
        if each: each()
        time.sleep(1)
    return False

def shot(n): run("xcrun", "simctl", "io", udid, "screenshot", f"shots/{n}.png")

def tap_close():
    try: items = json.loads(run("idb", "ui", "describe-all", "--udid", udid, timeout=30).stdout)
    except Exception: return
    for it in items:
        label = str(it.get("AXLabel") or "").lower()
        if "close" in label or "關閉" in label:
            f = it["frame"]; run("idb", "ui", "tap", "--udid", udid, str(int(f["x"] + f["width"] / 2)), str(int(f["y"] + f["height"] / 2)), timeout=30); return

for mode, opened, closed in [("banner", "橫幅載入完成", ""), ("full", "全螢幕打開", "全螢幕關閉"), ("reward", "獎勵廣告打開", "獎勵廣告關閉")]:
    log = f"shots/{mode}.log"
    with open(log, "w") as f:
        proc = subprocess.Popen(["xcrun", "simctl", "launch", "--console-pty", "--terminate-running-process", udid, BID], stdout=f, stderr=f, env=dict(os.environ, SIMCTL_CHILD_ADTEST_AUTO=mode))
        ok = wait(log, opened, 90); time.sleep(4); shot(f"{mode}-1")
        if not ok: bad.append(f"{mode} 沒出現")
        elif closed:
            if not wait(log, closed, 75, tap_close): bad.append(f"{mode} 關不掉")
            time.sleep(2); shot(f"{mode}-2")
        run("xcrun", "simctl", "terminate", udid, BID); proc.kill()
    print("==", mode); print("\n".join(l for l in open(log, encoding="utf-8", errors="ignore").read().splitlines() if "ADTEST" in l or "ERROR" in l or "AdMob" in l)[:3000])
print("結果", bad or "三種都成功"); sys.exit(1 if bad else 0)
