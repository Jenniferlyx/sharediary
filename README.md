# My Diary - Flutter App

A beautiful and simple diary application built with Flutter that allows you to record your daily thoughts, feelings, and experiences.

## Features

- ✨ **Beautiful Material Design 3 UI** - Modern, clean interface with smooth animations
- 📝 **Create Diary Entries** - Write about your day with titles and detailed content
- 🗓️ **Date Selection** - Choose any date for your entries
- 😊 **Mood Tracking** - Track your emotional state with colorful mood indicators
- 🔍 **View & Edit** - Read, edit, and manage your diary entries
- 💾 **Local Storage** - All data is stored locally on your device
- 📱 **Responsive Design** - Works perfectly on all screen sizes
- 🔄 **Pull to Refresh** - Easy navigation and data refresh

## Screenshots

The app includes three main screens:
1. **Home Screen** - Overview of all diary entries with beautiful cards
2. **Add Entry Screen** - Create new entries with mood selection and date picker
3. **Entry Detail Screen** - View, edit, and delete individual entries

## Getting Started

### Prerequisites

- Flutter SDK (3.0.0 or higher)
- Dart SDK
- Android Studio / VS Code with Flutter extensions
- iOS Simulator or Android Emulator

### Installation

1. **Clone or download this project**
   ```bash
   git clone <repository-url>
   cd diary_app
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run the app**
   ```bash
   flutter run
   ```

### Dependencies

The app uses the following key packages:
- `intl` - For date formatting and localization
- `shared_preferences` - For local data storage
- `path_provider` - For file system access

## Project Structure

```
lib/
├── main.dart              # App entry point
├── models/
│   └── diary_entry.dart   # Data model for diary entries
├── screens/
│   ├── home_screen.dart   # Main screen with entries list
│   ├── add_entry_screen.dart    # Create new entries
│   └── entry_detail_screen.dart # View/edit entries
└── services/
    └── diary_service.dart # Data management service
```

## How to Use

1. **Adding Entries**: Tap the + button to create a new diary entry
2. **Mood Selection**: Choose from 8 different moods (Happy, Sad, Angry, Excited, Calm, Anxious, Grateful, Confused)
3. **Date Picker**: Select any date for your entry
4. **Content Writing**: Write as much or as little as you want about your day
5. **Managing Entries**: Tap on any entry to view details, edit, or delete

## Data Storage

All diary entries are stored locally on your device using SharedPreferences. This ensures:
- Your data stays private and secure
- No internet connection required
- Fast access to your entries
- Data persistence across app restarts

## Customization

The app is designed to be easily customizable:
- Change colors in the theme configuration
- Modify mood options and colors
- Adjust UI spacing and typography
- Add new features like categories or tags

## Contributing

Feel free to contribute to this project by:
- Reporting bugs
- Suggesting new features
- Submitting pull requests
- Improving documentation

## License

This project is open source and available under the MIT License.

## Support

If you encounter any issues or have questions, please:
1. Check the existing issues
2. Create a new issue with detailed information
3. Contact the development team

---

**Happy Journaling! 📖✨**
