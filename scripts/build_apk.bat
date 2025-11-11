@echo off
echo "Building split APKs for release with android.env..."
flutter build apk --release --split-per-abi --dart-define-from-file=android.env %*