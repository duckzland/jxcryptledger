# JXLedger

A lightweight, local‑first crypto transaction ledger built with Flutter and Hive.  
It tracks balances, trades, and transaction trees.

## Features

- Your data stays on your device — everything is stored privately and securely.
- Track all your crypto activity in one place — buys, sells, transfers, and running balances.
- Switch between simple balance view and detailed trading view depending on what you need.
- Quickly find any coin with fast, offline search.
- Clean, easy-to-use interface designed to keep things clear and organized.

## Getting Started

1. Install Flutter (`stable` channel)
2. Create a `.env` file in the project root with `APP_SALT="your_salt_here"`
3. Run `flutter pub get`
4. Launch the app using the platform run script (passes `--development` for local IPC client/server handling):
   - **Windows:** `run-windows.bat` (or `run-windows.bat --profile`)
   - **Linux:** `./run-linux.sh`

### Windows Additional Step

1. Install NASM (required to compile BoringSSL native crypto):

   ```powershell
   winget install -e --id NASM.NASM
   ```

2. Restart your terminal or IDE so the updated `PATH` takes effect.

### Ubuntu Additional Step

1. Install Linux desktop build tools and NASM:

   ```bash
   sudo apt-get update && sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev nasm
   ```

2. Make the run script executable (first time only):

   ```bash
   chmod +x run-linux.sh
   ```

## License

MIT

## Disclaimer

JXLedger is provided “as is,” with no guarantees of accuracy, reliability, or data durability.  
You are solely responsible for any data you store in the app and for any financial decisions or losses that may result from using it.  
The author assumes no responsibility for lost data, corrupted storage, or monetary loss of any kind.
