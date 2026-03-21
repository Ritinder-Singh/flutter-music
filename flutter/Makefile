# PixelPod Flutter — Build shortcuts
#
# Usage:
#   make apk-prod          Build release APK for production
#   make apk-staging       Build release APK for staging
#   make web-prod          Build Flutter Web for production
#   make web-staging       Build Flutter Web for staging
#   make run-dev           Run in debug mode against local server
#   make test              Run all unit + widget tests
#   make screenshots       Regenerate UI screenshot goldens
#   make analyze           Run static analysis
#
# Edit config/production.json and config/staging.json with your server IPs
# before building. See GUIDE.md §5 for details.

.PHONY: apk-prod apk-staging web-prod web-staging run-dev test screenshots analyze clean

apk-prod:
	flutter build apk --release --dart-define-from-file=config/production.json

apk-staging:
	flutter build apk --release --dart-define-from-file=config/staging.json

web-prod:
	flutter build web --release --dart-define-from-file=config/production.json

web-staging:
	flutter build web --release --dart-define-from-file=config/staging.json

run-dev:
	flutter run --dart-define-from-file=config/development.json

test:
	flutter test test/unit/ test/widget/ --reporter expanded

screenshots:
	flutter test --update-goldens test/screenshots/ --reporter expanded

analyze:
	flutter analyze --fatal-warnings

clean:
	flutter clean && flutter pub get
