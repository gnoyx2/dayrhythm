# 데이리듬 모바일 앱

Android와 iPhone 앱은 Flutter로 빌드합니다. 생년월일과 설정은 앱 저장소에 보관하며, 그래프, 달력, 위험일, 통계는 설치 후 오프라인으로 사용할 수 있습니다. 기존 웹 앱에서 내보낸 JSON 백업은 **프로필 → 파일에서 복원**으로 가져올 수 있습니다.

| 설치 대상 | 최소 버전 | 빌드 산출물 |
| --- | --- | --- |
| iPhone | iOS 18 | Apple Watch 앱을 포함한 IPA |
| Apple Watch | watchOS 11 | iPhone IPA에 포함 |
| Android 휴대폰 | Android 10 (API 29) | 휴대폰 APK |
| Wear OS 워치 | Wear OS 3 (API 30) | 워치 APK |

## 워치 연동

1. 휴대폰과 워치를 페어링하고 양쪽에 앱을 설치합니다. Apple Watch 앱은 iPhone의 Watch 앱 또는 Xcode에서 설치할 수 있습니다.
2. 휴대폰 앱의 **프로필**에서 워치에 표시할 프로필을 선택합니다.
3. 워치에서 앱을 열면 선택한 프로필의 오늘 지수와 가까운 위험일이 표시됩니다. 워치는 마지막으로 받은 프로필 정보로 연결이 끊긴 뒤에도 지수를 계산합니다.

Apple 기기는 Watch Connectivity를 사용합니다. Android 기기는 직접 연결된 워치에 Wear OS Data Layer 메시지를 보냅니다. Android 휴대폰 APK와 워치 APK는 같은 앱 ID와 서명으로 빌드해야 합니다.

## 빌드

Flutter 3.44.9, Android SDK 36, Xcode 27.3에서 빌드했습니다. iOS 빌드에는 CocoaPods도 사용합니다. Android Gradle 명령은 Android Studio JDK 또는 JDK 17 이상을 지정한 터미널에서 실행합니다.

```sh
cd mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --release
cd android
./gradlew :wear:assembleRelease
```

휴대폰 APK는 `mobile/build/app/outputs/flutter-apk/app-release.apk`에 있고, 워치 APK는 `mobile/build/wear/outputs/apk/release/wear-release.apk`에 있습니다. 두 APK의 기본 설정은 로컬 설치용 디버그 키로 릴리스 빌드를 서명합니다. Play 배포용 빌드는 양쪽에 같은 배포 키를 지정합니다.

iOS 실기기 빌드는 Xcode에서 `ios/Runner.xcworkspace`를 열어 `Runner`와 `DayRhythmWatch`에 같은 서명 팀을 설정한 뒤 만듭니다.

```sh
cd mobile
flutter build ipa --release
```

페어링된 iPhone과 Apple Watch 시뮬레이터에서 확인하려면 `flutter build ios --simulator --debug -d <iPhone 시뮬레이터 ID>`를 실행합니다.
