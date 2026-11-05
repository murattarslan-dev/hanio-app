# Hanio App

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Bileşen kataloğu (Widgetbook)

`widgetbook/` ayrı bir Flutter uygulamasıdır: `lib/core/widgets` bileşenlerini açık/koyu tema,
telefon/tablet/masaüstü genişlikleri ve yazı ölçeğiyle gösterir.

```bash
cd widgetbook && flutter pub get && flutter run -d chrome --web-port 3001
```

`lib/core/widgets` altına eklenen her yeni paylaşılan bileşen katalogda bir use case alır.
Ayrıntılar: `widgetbook/README.md`.
