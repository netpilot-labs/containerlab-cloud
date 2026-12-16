# What VM-based kinds use on a cloud VM

CPU, memory, boot time and disk of VM-based containerlab kinds, measured on 16 December 2026 with [measure.py](measure.py). Each kind ran with its defaults and no startup config, with one data interface.

## One node

| Kind | Version | vCPU assigned | Memory assigned | Host memory, boot peak (GiB) | Host memory, idle (GiB) | Host CPU, boot peak (vCPU) | Host CPU, idle (vCPU) | Healthy after (s) | Image (GB) | Disk growth (GB) |
|---|---|---|---|---|---|---|---|---|---|---|
| [MikroTik CHR](../runs/2026-12-16-sizing-mikrotik-chr.txt) | 7.24.5 | 1 | 264 MiB | 0.2 | 0.2 | 0.4 | 0.02 | 50 | 0.23 | 0.14 |
| [FortiGate](../runs/2026-12-16-sizing-fortigate.txt) | 7.0.9 | 2 | 2 GiB | 1.2 | 1.1 to 1.2 | 1.8 | 0.03 to 0.04 | 65 | 0.60 | 0.12 |
| [Aruba AOS-CX](../runs/2026-12-16-sizing-aruba-aoscx.txt) | 10.17.1010 | 4 | 8 GiB | 1.9 to 2.0 | 2.0 | 2.8 to 2.9 | 0.4 | 65 | 1.08 | 0.05 |
| [Dell OS10](../runs/2026-12-16-sizing-dell-os10.txt) | 10.6.1.1 | 4 | 4 GiB | 3.3 | 3.4 | 3.0 | 0.3 | 156 | 2.38 | 0.19 |
| [vJunos-router](../runs/2026-12-16-sizing-vjunos-router.txt) | 26.2R1.7 | 4 | 5 GiB | 3.6 | 5.1 | 2.8 | 3.3 | 783 to 813 | 4.53 | 0.32 |
| [vJunos-switch](../runs/2026-12-16-sizing-vjunos-switch.txt) | 26.2R1.7 | 4 | 5 GiB | 4.1 | 5.1 | 2.9 | 3.3 | 964 to 994 | 5.13 | 0.32 |
| [Palo Alto PAN-OS](../runs/2026-12-16-sizing-pan-os.txt) | 11.2.8 | 2 | 6 GiB | 6.1 | 6.1 | 2.4 | 1.5 | 482 | 7.24 | 1.23 to 1.25 |
| [Nexus 9000v (lite image)](../runs/2026-12-16-sizing-nexus-9000v.txt) | 10.3(10) | 4 | 10 GiB | 9.7 to 9.8 | 9.7 to 9.9 | 3.3 | 0.3 | 276 | 2.59 | 2.31 |
| [Nexus 9000v (lite image), 6 GiB and 2 vCPU](../runs/2026-12-16-sizing-nexus-9000v.txt) | 10.3(10) | 2 | 6 GiB | 6.2 | 6.1 | 2.1 | 0.3 | 366 | 2.59 | 2.31 |

Two runs per kind, each after a reboot of the host. Where they differ, the cell shows both values. The Nexus row with 6 GiB and 2 vCPU is one run, with the settings containerlab's page gives for the lite image. The kind's defaults are the row above it.

- **vJunos used about 3.3 vCPU for the whole idle time**, with no traffic. Its memory was highest after it reported healthy.
- **"Healthy" is the launcher's check**: the node answered on its console and took its first settings. It does not say that every interface is up.

## Two nodes together

Two nodes of the same kind, linked to each other, on the same size of host. One run each.

| Kind | Memory, 1 node (GiB) | Memory, 2 nodes (GiB) | Idle CPU, 1 node (vCPU) | Idle CPU, 2 nodes (vCPU) | Healthy, 1 node (s) | Healthy, 2 nodes (s) |
|---|---|---|---|---|---|---|
| MikroTik CHR | 0.2 | 0.3 | 0.02 | 0.04 | 50 | 55 |
| FortiGate | 1.2 | 2.3 | 0.04 | 0.06 | 65 | 65 |
| Aruba AOS-CX | 2.0 | 3.9 | 0.4 | 0.9 | 65 | 66 |
| Dell OS10 | 3.4 | 6.8 | 0.3 | 0.6 | 156 | 151 |
| [vJunos-router](../runs/2026-12-16-sizing-vjunos-router-two-nodes.txt), launcher changed | 5.1 | 10.1 | 3.3 | 7.2 | 798 | 1116 |
| [vJunos-switch](../runs/2026-12-16-sizing-vjunos-switch-two-nodes.txt), launcher changed | 5.1 | 10.2 | 3.3 | 7.5 | 979 | 1419 |
| Palo Alto PAN-OS | 6.1 | 12.2 | 1.5 | 3.1 | 482 | 515 |
| Nexus 9000v (lite image) | 9.8 | 19.3 | 0.3 | 0.6 | 276 | 303 |

Two idle vJunos nodes use nearly all of an 8 vCPU host.

### vJunos can restart forever

We measured the two-node vJunos rows with one change to the vrnetlab launcher. With the image as vrnetlab builds it, neither pair became healthy in 60 minutes on this host.

Junos 26.2 sends most of its boot output to a file, so the console goes silent. The launcher restarts the VM after 300 checks with no console output, which is about 10 minutes. It does not reset that count when it restarts, so from then on it stops every new boot after about 5 seconds.

| Run | Console silent for | Result |
|---|---|---|
| vJunos-router, 1 node, 16 vCPU | 400 s | healthy after 753 s |
| vJunos-switch, 1 node, 16 vCPU | 602 s, then the launcher gave up | restarted every 5 s until we stopped it |
| vJunos-router, 2 nodes, 8 vCPU, limit raised | 589 s on both | healthy after 1116 s |
| vJunos-switch, 2 nodes, 8 vCPU, limit raised | 883 s and 908 s | healthy after 1419 s |

A bigger host does not prevent it. On `n2-standard-16`, one router failed in one run and became healthy in the next, and one switch failed in both of its runs. Both pairs failed there too. We kept the launcher log of one failed run, the switch in the table. The other failed runs on that host show the same pattern: 409 to 437 VM starts per node in 50 minutes. Output: [router](../runs/2026-12-16-sizing-vjunos-router-n2-standard-16.txt), [switch](../runs/2026-12-16-sizing-vjunos-switch-n2-standard-16.txt).

To raise the limit to about an hour, build this on top of your image and use the new tag in your topology:

```dockerfile
FROM vrnetlab/juniper_vjunos-router:26.2R1.7
RUN sed -i "s/self.spins > 300:/self.spins > 1800:/" /launch.py
```

## How each figure is read

| Figure | Source |
|---|---|
| Assigned | `-m` and `-smp` on the QEMU command line |
| Host memory | fall of `MemAvailable` in `/proc/meminfo` from just before the deploy. Page cache the kernel can drop is not counted. Boot peak: highest 5-second sample until healthy. Idle: average of the last minute of 15 minutes idle |
| Host CPU | busy time in `/proc/stat`, as a number of host vCPUs. Boot peak: highest 30-second average until healthy. Idle: average of the last 5 of the 15 minutes |
| Healthy | from the start of `containerlab deploy` until Docker reports the node healthy, checked every 5 seconds |
| Image | `docker images` |
| Disk growth | growth of used space on `/` from before the deploy to the end of the 15 minutes |

## The host

Google Compute Engine `n2-standard-8` (8 vCPU, 32 GB) in `us-central1-a` unless a row says otherwise, 100 GB `pd-balanced` disk, Ubuntu 24.04, kernel 7.0.0-1021-gcp, Docker 27.5.1 with overlay2, containerlab 0.83.0. A fresh VM for each kind. Kernel page merging (KSM) was off.

Images were built with [vrnetlab](https://github.com/srl-labs/vrnetlab) at commit `0bcfaad6`, except `mikrotik/chr:7.24.5`, which is public. This repository holds no vendor images: get yours from the vendor.

## Run it yourself

```bash
gcloud compute instances create sizing --zone=us-central1-a --machine-type=n2-standard-8 \
  --enable-nested-virtualization --image-family=ubuntu-2404-lts-amd64 --image-project=ubuntu-os-cloud \
  --boot-disk-size=100GB --boot-disk-type=pd-balanced
gcloud compute scp sizing/measure.py sizing: --zone=us-central1-a
gcloud compute ssh sizing --zone=us-central1-a
```

On the VM:

```bash
curl -sL https://containerlab.dev/setup | sudo -E bash -s "all"
sudo apt-get install -y make git sshpass
git clone https://github.com/srl-labs/vrnetlab
# put your qcow2 in the kind's folder, for example vrnetlab/juniper/vjunosrouter, and run: sudo make
sudo reboot
```

After the reboot, wait two minutes, then:

```bash
sudo python3 measure.py --kind mikrotik_chr --image mikrotik/chr:7.24.5
sudo python3 measure.py --kind mikrotik_chr --image mikrotik/chr:7.24.5 --nodes 2
```

Reboot between runs. The exact arguments of every run of ours are in the output files. After those runs `measure.py` gained the `vm_starts` count, a check that nodes stay healthy while idle, and clearer handling of a slow login. The way it reads the figures did not change.

Delete the VM when you are done: `gcloud compute instances delete sizing --zone=us-central1-a`.
