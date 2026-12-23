# Stress Diary: Fatima

- Username and hostname: `fusamfusam`, `fatimaa`
- System: Ubuntu on WSL, 8 CPU cores, 15 GB memory, 1007 GB virtual disk
- Date: 23 December 2026

The lines below come from `logs/metrics.csv`. Only the needed columns are shown.

## Normal values (idle)
89 readings between 06:30 and 06:38: CPU 0.5% on average (highest 2.1%), memory 3.8%, disk 0.13%.

## Experiment 1: CPU
```bash
for i in $(seq $(nproc)); do timeout 120 yes > /dev/null & done
```
- Time: 07:12:34 to 07:14:25
- CPU before / highest / after: 1.99% / 100% / 0.25%
- Mood: Happy, then **Tired** at 07:12:34 (limit 80%), then Worried at 07:14:32 because the Brain still expected high CPU, then Happy at 07:14:44

| timestamp | load_1min | cpu_usage_percent |
|---|---|---|
| 07:12:28 | 0.90 | 1.99 |
| 07:12:34 | 1.47 | 99.87 |
| 07:14:25 | 7.23 | 100.00 |
| 07:14:32 | 6.65 | 0.25 |

![Mazbot is Tired](images/fatima-cpu.png)

## Experiment 2: Disk
```bash
fallocate -l 1G ~/big.tmp
rm ~/big.tmp
```
- Time: 07:34:30 to 07:35:03
- Disk used before / during / after: 1.29 GB / 2.29 GB / 1.29 GB (0.13% / 0.23% / 0.13%)
- Mood: Happy, then **Hungry** at 07:34:35
- **The limit was lowered for this test.** The disk is 1007 GB, so I used a small 1 GB file and a lower limit. `disk_hungry_enter` in `config.json` was 0.2 during the test and went back to 90 after it. With the normal limit, an extra 1 GB (tested at 07:18:56) did not change the mood.

| timestamp | disk_used_gb | disk_usage_percent |
|---|---|---|
| 07:34:29 | 1.29 | 0.13 |
| 07:34:35 | 2.29 | 0.23 |
| 07:34:59 | 2.29 | 0.23 |
| 07:35:29 | 1.29 | 0.13 |

![Mazbot is Hungry](images/fatima-disk.png)

## Experiment 3: Memory
```bash
(head -c 2G /dev/zero; sleep 300) | tail -n 1 > /dev/null
```
- Time: 07:35:32 to about 07:35:54
- Memory before / highest: 3.88% / 19.18%. Mazbot was stopped at the end of the test, so there is no reading after it.
- Mood: Happy, then **Worried** at 07:35:35
- **The limit was lowered for this test.** `memory_worried_enter` was 10 during the test and went back to 90 after it.

| timestamp | memory_used_mb | memory_usage_percent |
|---|---|---|
| 07:35:29 | 617.22 | 3.88 |
| 07:35:35 | 2204.85 | 13.87 |
| 07:35:42 | 3048.80 | 19.18 |
| 07:35:54 | 2877.39 | 18.10 |

![Mazbot is Worried](images/fatima-memory.png)

## What I learned
- CPU: this computer idles under 3% and reaches 100% under load, so the 80% limit separates the two clearly.
- Disk and memory: normal use is far below 90%, so Hungry and Worried mean a real problem here and not normal work.
- After the CPU test the Brain needed about 12 seconds of quiet readings before it stopped expecting high CPU.

Claude wrote the helper script that ran the disk and memory tests, and put the readings into this file.
