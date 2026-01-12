# osxphotos-backup-wrapper

A robust Bash wrapper for [osxphotos](https://github.com/RhetTbull/osxphotos) designed to perform safe, incremental, and monthly-split full backups of your Apple Photos library.

## 📖 Overview

`osxphotos` is an amazing tool for exporting photos from Apple's Photos.app with metadata. However, running a full export on a massive library (e.g., 50,000+ photos) can sometimes lead to:
* High memory usage (OOM errors).
* Process termination due to single file errors.
* Difficulty in tracking progress.

**osxphotos-backup-wrapper** solves these issues by:
1.  **Chunking:** Splitting full backups into 1-month chunks. If one month fails, the script moves to the next, ensuring the bulk of your library is saved.
2.  **Incremental Mode:** Quickly backing up only photos added in the last 2 weeks (default).
3.  **Safety:** Includes a `--dry-run` mode and checks destination permissions before writing.

## ✨ Features

* **Split Execution:** Automatically calculates date ranges to process photos month-by-month (Full Mode).
* **Incremental Backups:** Defaults to exporting photos added in the last `2 weeks` for daily/weekly cron jobs.
* **Detailed Logging:** Logs every operation to a file (`~/osxphotos_backup.log`) and standard output.
* **Hidden Photos Support:** Automatically handles both Regular and Hidden photo albums.
* **Metadata Export:** Exports XMP sidecars, updates timestamps (`--touch-file`), and downloads missing cloud photos.

## ⚙️ Prerequisites

* **macOS**: This script utilizes macOS-specific `date` command options and automates Apple Photos.
* **osxphotos**: The core Python tool.
    ```bash
    # Install via pipx (recommended)
    pipx install osxphotos
    
    # Or via pip
    pip install osxphotos
    ```

## 🚀 Installation

1.  Clone this repository or download the script.
    ```bash
    git clone [https://github.com/YOUR_USERNAME/osxphotos-backup-wrapper.git](https://github.com/YOUR_USERNAME/osxphotos-backup-wrapper.git)
    cd osxphotos-backup-wrapper
    ```

2.  Make the script executable.
    ```bash
    chmod +x osxphotos_backup.sh
    ```

## 📝 Usage

### 1. Dry Run (Check Mode)
Simulate the backup process without writing any files. Useful for verifying settings.
```bash
./osxphotos_backup.sh --check --dest "/Volumes/MyExternalDrive/PhotosBackup"
```

### 2. Full Backup (First Run)
Scans your library from the `START_YEAR` (Default: 2000) to the present, processing one month at a time.
```bash
./osxphotos_backup.sh --full --dest "/Volumes/MyExternalDrive/PhotosBackup"
```

### 3. Incremental Backup (Daily/Routine)
Exports photos added in the last 2 weeks. Ideal for frequent execution.
```bash
./osxphotos_backup.sh --dest "/Volumes/MyExternalDrive/PhotosBackup"
```

### Options
| Option | Description |
| :--- | :--- |
| `--full` | Run full scan (split by month). |
| `--check` / `--dry-run` | Run in simulation mode. No files are written. |
| `--dest <path>` | Specify the destination directory. |
| `--help` | Show help message. |

## 🔧 Configuration (Advanced)

You can override default settings by setting environment variables before running the script.

```bash
# Example: Change log file location and start year
export LOG_FILE="./my_backup.log"
export START_YEAR="2010"
./osxphotos_backup.sh --full --dest "..."
```

| Variable | Default | Description |
| :--- | :--- | :--- |
| `BACKUP_DEST` | `./photos_backup` | Default destination if `--dest` is not provided. |
| `LOG_FILE` | `~/osxphotos_backup.log` | Path to the log file. |
| `START_YEAR` | `2000` | The starting year for Full Backup scans. |
| `OSXPHOTOS_BIN` | `(auto-detected)` | Path to the `osxphotos` executable. |

## 🤖 Automation (Cron)

To run this script automatically every day at 3:00 AM:

1.  Open your crontab:
    ```bash
    crontab -e
    ```
2.  Add the following line:
    ```cron
    0 3 * * * /path/to/osxphotos_backup.sh --dest "/Volumes/BackupDrive/Photos" >> /tmp/cron_photos.log 2>&1
    ```

> **⚠️ Important Note on Permissions:**
> macOS Terminal (or `cron`) requires **"Full Disk Access"** or permission to access **"Photos"** to export files effectively. Go to `System Settings` -> `Privacy & Security` -> `Full Disk Access` and add your Terminal app or `cron` if you encounter permission errors.

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgements

* [osxphotos](https://github.com/RhetTbull/osxphotos) by Rhet Turnbull - The powerful engine behind this script.
