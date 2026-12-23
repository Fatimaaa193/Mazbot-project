# Stress Diary: [Your Name]

Copy this file, name it after yourself (for example `omar.md`), and fill it from your own computer.

- Username and hostname (`whoami; hostname`):
- CPU cores (`nproc`):
- Date:

Keep Mazbot running in one terminal and type the commands in a second one.
See the matching history lines with `tail -n 25 logs/metrics.csv`.

## Experiment 1: CPU
```bash
for i in $(seq $(nproc)); do timeout 120 yes > /dev/null & done
```
- Start / end time:
- CPU before / highest / after:
- Mazbot's mood during the test:
- Screenshot (pet, username and hostname visible): `images/[name]-cpu.png`
- Matching lines from `logs/metrics.csv`:

## Experiment 2: Disk
```bash
fallocate -l 1G big.tmp
rm big.tmp
```
Wait about 20 seconds between the two commands.
- Start / end time:
- Disk used (GB) before / during / after:
- Mazbot's mood during the test:
- Screenshot: `images/[name]-disk.png`
- Matching lines from `logs/metrics.csv`:

## Experiment 3: Memory
```bash
(head -c 2G /dev/zero; sleep 60) | tail -n 1 > /dev/null
```
- Start / end time:
- Memory before / highest / after:
- Mazbot's mood during the test:
- Screenshot: `images/[name]-memory.png`
- Matching lines from `logs/metrics.csv`:

## What I learned
- Which threshold fits my computer, and why:
