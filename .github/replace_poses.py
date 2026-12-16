import os
import re
import subprocess
import zipfile
import plistlib

UA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36"


def download(url, out):
    html = subprocess.check_output(["curl", "-sL", "-A", UA, url]).decode("utf-8", "ignore")
    links = re.findall(r'https://download[^"\' ]+', html)
    assert links, "no direct link for " + url
    subprocess.check_call([
        "curl", "-sL", "-A", UA, "-e", "https://www.mediafire.com/", "-o", out, links[0]
    ])


os.makedirs("zips", exist_ok=True)
download("https://www.mediafire.com/file/j95x7264mo5gzrg/Pose+para+remplazar+por+estos.zip/file", "zips/pose1.zip")
download("https://www.mediafire.com/file/tum9t43k1fiithq/Pose+replazar+por+esta.zip/file", "zips/pose2.zip")

base = "ThreeOneOSFive/Assets.xcassets"
done = 0
for zp in ["zips/pose1.zip", "zips/pose2.zip"]:
    with zipfile.ZipFile(zp) as z:
        for name in z.namelist():
            if "__MACOSX" in name or name.endswith("/"):
                continue
            bn = os.path.basename(name)
            m = re.match(r"Pose(\d\d)\.bin$", bn)
            if not m:
                continue
            data = z.read(name)
            idx = data.find(b"bplist00")
            assert idx > 0 and data[:idx].startswith(b"3105PATCH"), bn
            pl = plistlib.loads(data[idx:])
            pl["schemaVersion"] = 2
            out = data[:idx] + plistlib.dumps(pl, fmt=plistlib.FMT_BINARY, sort_keys=False)
            dst = os.path.join(base, "Pose" + m.group(1) + ".dataset", bn)
            assert os.path.isfile(dst), dst
            with open(dst, "wb") as f:
                f.write(out)
            print("replaced", dst, len(out))
            done += 1
assert done == 8, done
