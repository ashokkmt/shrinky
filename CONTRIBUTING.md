# Contributing to Shrinky

Thanks for your interest in contributing to Shrinky.

Shrinky is an Android image optimization app built with Flutter and Rust, focused on fast, on-device image compression and editing.

## Before You Start

Please open an issue before working on:

* Large architectural changes
* New image formats
* Major UI redesigns
* New dependencies

This helps avoid duplicate work and keeps the project focused.

## Development Setup

Install dependencies:

```bash
make setup
```

Run the app:

```bash
make run
```

Build a release APK:

```bash
make apk
```

Build an Android App Bundle:

```bash
make aab
```

## Code Style

### Flutter

Format code before submitting:

```bash
dart format .
flutter analyze
```

### Rust

Format Rust code:

```bash
cargo fmt
```

## Pull Requests

Please keep pull requests focused and easy to review.

Good examples:

* Bug fixes
* Performance improvements
* Documentation updates
* Small features

Large changes should be discussed first.

## Testing

Manual testing on a real Android device is currently the primary validation method for Shrinky.

Automated tests and benchmarks exist but may not accurately reflect real-world device performance in all scenarios.

When submitting changes, please describe:

* What was changed
* How it was tested
* Device(s) used for testing

## Project Focus

Current production focus:

* JPEG compression
* Crop
* Resize
* Rotate
* Flip
* Target-size optimization

PNG, WebP, and AVIF support are experimental and under active development.

## License

By contributing to Shrinky, you agree that your contributions will be licensed under the Apache License 2.0 used by this project.
