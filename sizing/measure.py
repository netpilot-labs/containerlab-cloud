#!/usr/bin/env python3
"""Measure what a VM-based containerlab kind uses on this host: CPU, memory, boot time and disk.

  sudo python3 measure.py --kind juniper_vjunosrouter --image vrnetlab/juniper_vjunos-router:26.2R1.7
  sudo python3 measure.py ... --nodes 2              two nodes, linked to each other
  sudo python3 measure.py ... --env QEMU_MEMORY=6144 a setting other than the kind's default

Run it on a host that does nothing else, after a reboot. It deploys the lab with no startup config, samples the host
every 5 seconds until every node is healthy and for --idle minutes after, then destroys the lab.

How each figure is read:
  host memory  fall of MemAvailable in /proc/meminfo from its 30-second average before the deploy. Page cache that the
               kernel can drop is not counted. "boot peak" is the highest sample from deploy to healthy, "idle" the
               average of the last minute.
  qemu RSS     VmRSS in /proc/<pid>/status, summed over the QEMU processes, at the end of the idle time.
  host CPU     busy time in /proc/stat (user, nice, system, irq, softirq; guests are inside user) as a number of host
               vCPUs. "boot peak" is the highest 30-second average, "idle" the average of the last 5 minutes.
  healthy      from the start of `containerlab deploy` until Docker reports the last node healthy.
  disk         growth of the used space on / from just before the deploy to the end of the idle time.
  assigned     -m and -smp on the QEMU command line.
"""
import argparse
import datetime
import glob
import json
import os
import re
import subprocess
import sys
import tempfile
import time

STEP = 5
HZ = os.sysconf("SC_CLK_TCK")


def sh(*cmd, check=True):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if check and r.returncode:
        sys.exit(f"{' '.join(cmd)} failed:\n{r.stdout}{r.stderr}")
    return r.stdout.strip()


def meminfo(key):
    with open("/proc/meminfo") as f:
        return next(int(line.split()[1]) for line in f if line.startswith(key + ":"))


def cpu_ticks():
    with open("/proc/stat") as f:
        user, nice, system, _idle, _iowait, irq, softirq, steal = map(int, f.readline().split()[1:9])
    return user + nice + system + irq + softirq, steal


def disk_used_mb():
    s = os.statvfs("/")
    return (s.f_blocks - s.f_bfree) * s.f_frsize / 1e6


def sample():
    busy, steal = cpu_ticks()
    return {"t": time.monotonic(), "avail": meminfo("MemAvailable") / 1024, "busy": busy, "steal": steal}


def cores(a, b, key="busy"):
    return (b[key] - a[key]) / HZ / (b["t"] - a["t"])


def qemu():
    """(RSS in MiB, -m, -smp) of each QEMU process."""
    found = []
    for path in glob.glob("/proc/[0-9]*/cmdline"):
        try:
            argv = open(path).read().split("\0")
            if "qemu-system" not in argv[0]:
                continue
            status = open(path.replace("cmdline", "status")).read()
        except (FileNotFoundError, ProcessLookupError):
            continue
        rss = int(re.search(r"VmRSS:\s+(\d+)", status).group(1)) / 1024
        arg = {f: argv[argv.index(f) + 1] for f in ("-m", "-smp") if f in argv}
        found.append((rss, arg.get("-m"), arg.get("-smp")))
    return found


def by_minute(samples, avail0):
    print("minute  memory MiB  CPU vCPU")
    per_min = 60 // STEP
    for i in range(per_min, len(samples), per_min):
        print(f"{i // per_min:6d}  {avail0 - samples[i]['avail']:10.0f}  {cores(samples[i - per_min], samples[i]):8.2f}")


def vm_starts(name):
    """How often the launcher in the container started its VM: more than 1 means it gave up on a boot and tried again."""
    r = subprocess.run(["docker", "logs", name], capture_output=True, text=True, errors="replace")
    return len(re.findall(r"qemu cmd:", r.stdout + r.stderr))


def topology(a):
    lines = ["name: sizing", "topology:", "  nodes:"]
    for i in range(1, a.nodes + 1):
        lines += [f"    n{i}:", f"      kind: {a.kind}", f"      image: {a.image}"]
        if a.env:
            lines += ["      env:"] + [f'        {k}: "{v}"' for k, v in (e.split("=", 1) for e in a.env)]
    lines += ["  links:"]
    if a.nodes == 1:
        lines += ["    - type: dummy", "      endpoint:", "        node: n1", "        interface: eth1"]
    else:
        lines += [f'    - endpoints: ["n{i}:eth1", "n{i + 1}:eth1"]' for i in range(1, a.nodes, 2)]
    return "\n".join(lines) + "\n"


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--kind", required=True)
    p.add_argument("--image", required=True)
    p.add_argument("--nodes", type=int, default=1)
    p.add_argument("--env", action="append", default=[], metavar="NAME=VALUE")
    p.add_argument("--idle", type=float, default=15, help="minutes to watch after the last node is healthy")
    p.add_argument("--timeout", type=float, default=60, help="minutes to wait for healthy")
    p.add_argument("--login", metavar="USER:PASSWORD", help="log in over SSH at the end and run --version-command")
    p.add_argument("--version-command", default="show version")
    a = p.parse_args()
    if a.idle < 5:
        sys.exit("--idle must be at least 5: the idle CPU figure is an average of 5 minutes")
    if os.geteuid():
        sys.exit("run it as root: sudo python3 measure.py ...")
    if sh("docker", "ps", "-q") or qemu():
        sys.exit("containers or VMs are already running: use an idle host")

    work = tempfile.mkdtemp(prefix="sizing-")
    topo = os.path.join(work, "sizing.clab.yml")
    with open(topo, "w") as f:
        f.write(topology(a))
    print(f"# {datetime.datetime.now(datetime.timezone.utc):%Y-%m-%dT%H:%M:%SZ}", " ".join(sys.argv))
    print(topology(a), end="")
    print("host:", os.cpu_count(), "vCPU,", round(meminfo("MemTotal") / 1024), "MiB, up",
          round(float(open("/proc/uptime").read().split()[0])), "s,",
          re.search(r"model name\s*: (.*)", open("/proc/cpuinfo").read()).group(1))
    print("versions: kernel", os.uname().release + ", containerlab", sh("containerlab", "version", "--short") + ", docker",
          sh("docker", "version", "-f", "{{.Server.Version}}"), sh("docker", "info", "-f", "{{.Driver}}"))
    print("KSM (host page merging):", open("/sys/kernel/mm/ksm/run").read().strip(), flush=True)

    base = []
    for _ in range(7):
        base.append(sample())
        time.sleep(STEP)
    avail0 = sum(s["avail"] for s in base) / len(base)
    cpu0 = cores(base[0], base[-1])
    os.sync()
    disk0 = disk_used_mb()

    names = [f"clab-sizing-n{i}" for i in range(1, a.nodes + 1)]
    log = open(os.path.join(work, "deploy.log"), "w")
    samples, healthy, start = [sample()], {}, time.monotonic()
    deploy = subprocess.Popen(["containerlab", "deploy", "-t", topo], stdout=log, stderr=subprocess.STDOUT, cwd=work)
    try:
        while True:
            time.sleep(STEP)
            samples.append(sample())
            now = time.monotonic() - start
            if deploy.poll():
                sys.exit("containerlab deploy failed:\n" + open(log.name).read())
            for n in names:
                ok = sh("docker", "inspect", "-f", "{{.State.Health.Status}}", n, check=False) == "healthy"
                if ok and n not in healthy:
                    healthy[n] = now
                    print(f"{n} healthy after {now:.0f} s", flush=True)
                elif not ok and n in healthy:
                    by_minute(samples, avail0)
                    print(f"RESULT {n} was healthy and is not any more, after {now:.0f} s")
                    sys.exit(1)
            if len(healthy) < a.nodes:
                if now > a.timeout * 60:
                    by_minute(samples, avail0)
                    print(f"RESULT not healthy after {a.timeout:.0f} min; VM starts per node {[vm_starts(n) for n in names]}")
                    sys.exit(1)
            elif now > max(healthy.values()) + a.idle * 60:
                break

        boot_end = start + max(healthy.values())
        boot = [s for s in samples if s["t"] <= boot_end + STEP]
        span = min(30 // STEP, len(boot) - 1)
        peak = max(range(span, len(boot)), key=lambda i: cores(boot[i - span], boot[i]))
        last = samples[-1]
        last_min = samples[-60 // STEP:]
        five = samples[-(300 // STEP) - 1]
        vms = qemu()
        os.sync()
        result = {
            "kind": a.kind, "image": a.image, "nodes": a.nodes, "env": a.env,
            "assigned": sorted({f"-m {m} -smp {s}" for _, m, s in vms}),
            "vm_starts": [vm_starts(n) for n in names],
            "healthy_s": round(max(healthy.values())),
            "mem_boot_peak_mib": round(avail0 - min(s["avail"] for s in boot)),
            "mem_idle_mib": round(avail0 - sum(s["avail"] for s in last_min) / len(last_min)),
            "qemu_rss_mib": [round(v[0]) for v in vms],
            "cpu_boot_peak_vcpu": round(cores(boot[peak - span], boot[peak]), 2),
            "cpu_boot_avg_vcpu": round(cores(boot[0], boot[-1]), 2),
            "cpu_idle_vcpu": round(cores(five, last), 2),
            "cpu_before_vcpu": round(cpu0, 2),
            "cpu_steal_vcpu": round(cores(samples[0], last, "steal"), 3),
            "disk_growth_mb": round(disk_used_mb() - disk0),
        }
        by_minute(samples, avail0)
        print(sh("docker", "ps", "-s", "--format", "table {{.Names}}\t{{.Status}}\t{{.Size}}"))
        if a.login:
            user, password = a.login.split(":", 1)
            ip = sh("docker", "inspect", "-f", "{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}", names[0])
            try:
                out = subprocess.run(
                    ["sshpass", "-p", password, "ssh", "-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null",
                     "-o", "LogLevel=ERROR", f"{user}@{ip}", a.version_command],
                    capture_output=True, text=True, timeout=90, stdin=subprocess.DEVNULL)
                seen = [line.strip() for line in out.stdout.splitlines() if re.search(r"version|junos:", line, re.I)][:6]
                print("the node reports:", *(seen or [f"nothing (exit {out.returncode}) {out.stderr.strip()}"]), sep="\n  ")
            except subprocess.TimeoutExpired:
                print("the node reports: nothing, the login took more than 90 s")
        print("RESULT", json.dumps(result), flush=True)
    finally:
        sh("containerlab", "destroy", "-t", topo, "--cleanup", check=False)


if __name__ == "__main__":
    main()
