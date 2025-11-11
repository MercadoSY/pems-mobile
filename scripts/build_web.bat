@echo off
echo "Building Web for release with web.env..."
flutter build web --release --dart-define-from-file=web.env %*