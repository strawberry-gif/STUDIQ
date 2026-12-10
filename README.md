# STUDIQ

**Your academic life, organized.**

STUDIQ is an offline-first student study companion built with Flutter. It helps students turn their own learning materials into interactive study activities, track academic performance, and manage focused study sessions — all directly on their device.

## Features

### Study Materials

- Import PDF, DOCX, and TXT documents.
- Extract readable text directly on your device.
- Organize and manage imported reviewers.
- Generate study activities from your uploaded materials.

### Interactive Study Activities

Turn your reviewers into different ways to practice:

- **Flashcards** – Review important concepts and definitions.
- **Multiple Choice** – Test your understanding through questions and choices.
- **True or False** – Practice identifying correct and incorrect statements.
- **Identification** – Recall terms and concepts using your own knowledge.
- **Matching** – Match related terms and information.
- **Review Mistakes** – Practice questions you previously answered incorrectly.

### GWA Tracker

- Add and manage subjects.
- Record grades and academic units.
- Calculate semester and cumulative GWA.
- Support different grading systems, including custom grading scales.
- Monitor academic performance.

### Focus Timer

- Built-in Pomodoro timer.
- Configurable focus and break durations.
- Daily study goals.
- Focus session history and statistics.
- Local study notifications.

### Offline-First Experience

- No account registration.
- No internet connection required for core features.
- Local SQLite database.
- Documents and study progress remain on your device.
- No cloud-based AI processing.

## Technology Stack

| Technology                  | Purpose                      |
| --------------------------- | ---------------------------- |
| Flutter                     | Mobile application framework |
| Dart                        | Programming language         |
| SQLite                      | Local database               |
| sqflite                     | SQLite integration           |
| Syncfusion PDF              | PDF text extraction          |
| Archive                     | DOCX file processing         |
| XML                         | Word document parsing        |
| File Picker                 | Document importing           |
| Flutter Local Notifications | Study reminders              |
| Plus Jakarta Sans           | Application typography       |

## How Study Generation Works

STUDIQ uses a local, rule-based study generation engine instead of an external AI service.

When a document is uploaded:

1. The application extracts readable text from the document.
2. The extracted content is cleaned and organized.
3. The study generator identifies potential facts, terms, and definitions.
4. Suitable content is converted into flashcards and quiz questions.
5. Generated activities are saved locally for future review.

**Important:** Generated questions are based on the information found in your uploaded document. The application does not use an online AI model to generate or verify answers.

## Supported Documents

| Format      | Support                          |
| ----------- | -------------------------------- |
| PDF         | Selectable text                  |
| DOCX        | Supported                        |
| TXT         | Supported                        |
| Scanned PDF | Not supported (OCR not included) |
| DOC         | Not supported                    |

Documents must contain sufficient readable text to generate study activities.

## Getting Started

### Requirements

- Flutter SDK
- Dart SDK
- Android Studio or Visual Studio Code
- Android device or emulator

### Installation

Clone the repository:

```bash
git clone https://github.com/strawberry-gif/STUDIQ.git
```

Navigate to the project directory:

```bash
cd STUDIQ
```

Install dependencies:

```bash
flutter pub get
```

Run the application:

```bash
flutter run
```

### Build APK

Generate a release APK:

```bash
flutter build apk --release
```

The APK will be available at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

## Data & Privacy

STUDIQ is designed around local data storage.

Your imported documents, extracted text, generated study activities, quiz results, grades, and focus session records are stored locally using SQLite.

The application does not require an online account or cloud-based AI service to use its core study features.

Uninstalling the application or erasing its local data may permanently remove information stored on the device. Keep your own backups when necessary.


---

**STUDIQ**

*Study smarter. Stay organized. Keep progressing.*

