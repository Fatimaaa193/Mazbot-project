# SysPet - Bug Stories

Three real problems from our work on this project. Each one has the error, what we thought, what it really was, and the fix.

## Bug 1: Mazbot was Scared instead of Worried (Omar, 23 Dec 2026)

### The error
Omar filled the memory with this command to make Mazbot Worried:

    (head -c 2750M /dev/zero; sleep 90) | tail > /dev/null

Memory went above the 90% limit, but Mazbot showed **Scared**:

    Security alert: Unknown high-CPU process detected: tail (PID 22029, over 75%)

![Mazbot Scared during the memory test](stress-diary/images/omar-memory-scared.png)

### What we thought
High memory means Worried, so the test should show Worried.

### What it really was
Two rules worked together:
- `tail` had to read 2750 MB, so it used more than 75% of one core. It is not in the `ALLOWED` list in `guard/guard_dog.sh`, so the Guard Dog raised an alert.
- `choose_mood` in `senses/logger.sh` checks Scared before Worried, and the first rule that matches wins.

Mazbot was right. Our test command was the problem.

### The fix
We did not change the Guard Dog. Omar filled the memory with `python3`, which is in the `ALLOWED` list:

    python3 -c 'import time; x = b"x" * (2750 << 20); time.sleep(90)' &

Memory reached 93% and Mazbot became Worried. The readings are in [Omar's stress diary](stress-diary/omar.md).

### Lesson
One test can trigger more than one rule, so the order of the rules matters.

## Bug 2: Mazbot did not become Hungry (Fatima, 23 Dec 2026)

### The error
Fatima added a 1 GB file to make Mazbot Hungry:

    fallocate -l 1G ~/big.tmp

There was no error message, but Mazbot stayed **Happy**:

![Mazbot still Happy during the disk test](bug-images/fatima-not-hungry.png)

The file was really there. These are the readings from `logs/metrics.csv`:

| timestamp | disk_used_gb | disk_usage_percent |
|---|---|---|
| 07:18:49 | 1.29 | 0.13 |
| 07:18:56 | 2.29 | 0.23 |
| 07:19:21 | 2.29 | 0.23 |

### What we thought
1 GB is a big file, so it should be enough to make Mazbot Hungry.

### What it really was
Hungry depends on the **percentage** of the disk that is used, not on the size of one file. The WSL disk is 1007 GB, so 1 GB is only about 0.1% of it. The Hungry limit is 90%. Mazbot was right to stay Happy.

### The fix
The code did not need a change. For the test only, we lowered `disk_hungry_enter` in `config.json` from 90 to 0.2 and added the 1 GB file again. Mazbot became Hungry at 07:34:35. Then we deleted the file and put the limit back to 90.

![Mazbot is Hungry](stress-diary/images/fatima-disk.png)

Omar tested the normal limit with a 906 GB file, and Mazbot became Hungry at 90.2%.

### Lesson
Before a test, compare the numbers with the limit.

## Bug 3: Git push failed with error 403 (Hamdy, 23 Dec 2026)

### The error
The commit worked, but the push did not:

    remote: Permission to Fatimaaa193/Mazbot-project.git denied to hamdyadelh-commits.
    fatal: unable to access '...': The requested URL returned error: 403

![Push denied with error 403](bug-images/hamdy-push-403.jpg)

### What we thought
Hamdy's account had no write access to the repository.

### What it really was
We checked the repository settings, and Hamdy was already a Collaborator. The problem was the access token used as the password: it did not allow writing to the repository.

### The fix
Hamdy made a new classic token with the `repo` permission and pushed again. The commit was still saved on the computer, so no work was lost.

![The same push working with the new token](bug-images/hamdy-push-fixed.jpg)

### Lesson
An account and its token have separate permissions. Error 403 means that GitHub knows who you are but does not allow the action.

---

# Earlier bugs from the Python version

These are from the first Python collector, before we rewrote it in Bash. We have no screenshots of them.

## Python bug 1: NameError in CPU Usage Function

### Problem
The program raised a NameError because `get_cpu_usage()` was defined below the main execution block.

### Cause
Python executed the main block before reaching the function definition.

### Fix
Moved the function definition above the main execution block.

### Lesson
Functions must be defined before code tries to call them during execution.

## Python bug 2: SyntaxError in Disk Information Function

### Problem
The program reported a syntax error while defining the disk information dictionary.

### Cause
A closing curly brace was missing.

### Fix
Added the missing closing brace.

### Lesson
Dictionary brackets and braces must be correctly opened and closed.

## Python bug 3: NameError in Disk Information Function

### Problem
The program raised a NameError when trying to call `get_disk_info()`.

### Cause
The function was defined below the main execution block.

### Fix
Moved the function definition above the main execution block.

### Lesson
Organizing functions before the main execution block prevents this type of error.
