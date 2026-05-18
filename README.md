# 🌌 Aliyaa Send (Sendaliya)

[![Aetheric UI](https://img.shields.io/badge/UI-Aetheric%20Premium-6366F1?style=for-the-badge&logo=flutter)](https://github.com/guhandesktop-beep/aliyaa_send)
[![Platform](https://img.shields.io/badge/Platform-Cross%20Platform-8B5CF6?style=for-the-badge)](https://github.com/guhandesktop-beep/aliyaa_send)
[![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)](LICENSE)

**Aliyaa Send** (also known as **Sendaliya**) is a premium, modernized cross-platform file-sharing application built on Flutter. Powered by the stunning **Aetheric UI** design language, it lets you securely share files, media, and folders over your local network at lightning-fast speeds—without needing an active internet connection.

---

## ✨ Premium Features

### 🎨 Aetheric UI & Color System
* **Premium Indigo Theme (`0xFF6366F1`):** Complete removal of the legacy LocalSend teal-green. The entire app has been revamped with a modern, elegant indigo & purple gradient system.
* **Fluid Micro-Animations:** Clean glide transitions and interactive hover elements that make sharing feel premium and alive.
* **Platform-Aware Responsive Navigation:** Seamless Top Navigation for desktop layouts and Bottom Navigation for mobile screens.

### 📁 Advanced Local Transfer
* **Context-Aware Segments:** Segments folder transfers from individual file transfers, allowing you to easily browse and expand shared folder structures directly within the app.
* **Desktop Drag & Drop:** Drop any file or directory directly onto the desktop application dashboard to immediately queue it for sharing.
* **Privacy-First Connect PIN:** Dynamic 3-digit PIN derived from your active local IP for secure and hassle-free manual device pairing.

---

## 🚀 How It Works

Aliyaa Send communicates peer-to-peer using a secure REST API. All transfers are protected via peer-verified SSL/TLS certificates generated on the fly. 

> [!NOTE]
> All files remain strictly inside your offline local network. No external servers, no internet connection, and zero third-party data tracking.

---

## 🛠️ Getting Started

### Prerequisites
* **Flutter SDK** (latest stable version)
* **Rust compiler** (for desktop building extensions)

### Build Instructions
1. Clone this repository:
   ```bash
   git clone https://github.com/guhandesktop-beep/aliyaa_send.git
   ```
2. Navigate into the app workspace:
   ```bash
   cd aliyaa_send/app
   ```
3. Fetch dependencies:
   ```bash
   flutter pub get
   ```
4. Run the application:
   ```bash
   flutter run
   ```

---

## ⚡ Deployment & Building

These commands compile the production-ready optimized binaries for different platforms:

### 📱 Mobile
* **Android APK:** `flutter build apk`
* **iOS App:** `flutter build ipa`

### 💻 Desktop
* **Windows (exe):** `flutter build windows`
* **macOS:** `flutter build macos`
* **Linux:** `flutter build linux`

---

## 🔒 Security & Ports

If your firewall blocks connections, ensure the following ports are allowed on your router/system:

| Traffic Type | Protocol | Port  | Action |
|--------------|----------|-------|--------|
| Incoming     | TCP, UDP | 53317 | **Allow** |
| Outgoing     | TCP, UDP | Any   | **Allow** |

*Note: Make sure **AP Isolation / Client Isolation** is disabled on your Wi-Fi router settings.*

---

## 📄 License
This project is licensed under the MIT License.
