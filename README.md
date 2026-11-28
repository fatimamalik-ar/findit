# FindIt

A campus lost-and-found app built with **Flutter** and **Firebase**. Students can post items they lost or found, search and filter the list, and contact the person who posted an item.

**Live demo:** https://findit-58c3a.web.app

## Screenshots

| Login | Home | Post item |
|-------|------|-----------|
| ![Login](screenshots/login.png) | ![Home](screenshots/home.png) | ![Post item](screenshots/post.png) |

## Features

- Email and password sign up and login (Firebase Authentication)
- Post a lost or found item with a name, place and type
- Items are saved in the cloud and update on screen in real time (Cloud Firestore)
- Search by item name or place, and filter by Lost or Found
- Contact button shows the email of the person who posted
- Only the person who posted an item can mark it as returned
- Light and dark theme, and a layout that fits both phone and desktop screens

## Tech stack

- Flutter and Dart
- Firebase Authentication
- Cloud Firestore, with security rules that allow only signed-in users to read, and only the owner to edit or delete
- Firebase Hosting

## Run it locally

1. Install [Flutter](https://docs.flutter.dev/get-started/install).
2. Clone this repository:
   ```
   git clone https://github.com/fatimamalik-ar/findit.git
   cd findit
   ```
3. Get the packages:
   ```
   flutter pub get
   ```
4. Run it in Chrome:
   ```
   flutter run -d chrome
   ```

## Planned next

- Photo upload for items
- A "My posts" filter
- Running and testing on an Android device

## Author

Fatima Zaheer, BSc Computer Science, Air University Multan