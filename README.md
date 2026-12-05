# 차있지 아이폰 앱 (SwiftUI)

충전몇층 아이폰 앱(evchargemap-ios)을 바탕으로 만든 차있지 iOS 앱입니다. 안드로이드 차있지(com.chaitji.app)와 같은 Firebase 프로젝트 **chaitji** 와 포인트 서버(functions, asia-northeast3)를 씁니다.

- 번들 ID: `com.chaitji.app` · 앱 이름: 차있지 · 애플 팀 6625RDK4Y6 (충전몇층과 같은 계정)
- 탭: 홈 · 주행기록 · 혜택 · 상품권 · 마이 (지도·게시판 없음)
- 프로젝트 파일은 XcodeGen(`project.yml`)으로 만듭니다: `xcodegen generate`

## 사장님이 해주실 것 (콘솔 설정, 한 번만)
1. **App Store Connect** → 새 앱 "차있지", 번들 ID `com.chaitji.app` (developer.apple.com 에서 Identifier 먼저 등록: Sign in with Apple, Push, App Attest 켜기). 만든 앱의 Apple ID 를 `codemagic.yaml` 의 `APP_STORE_APPLE_ID` 에 넣습니다.
2. **Firebase 콘솔 (chaitji)** → 앱 추가 → iOS → 번들 ID `com.chaitji.app` → `GoogleService-Info.plist` 를 `Chaitji/Resources/` 에 넣기. `REVERSED_CLIENT_ID` 값을 `Config/Secrets.public.xcconfig` 의 `GOOGLE_REVERSED_CLIENT_ID` 에.
   - Authentication → 로그인 방법 → **Apple** 사용 설정
   - App Check → iOS 앱 → **App Attest** 등록
   - Cloud Messaging → APNs 인증 키(.p8) 업로드 (푸시 알림)
3. **카카오 개발자** (차있지 앱 1657649) → 플랫폼 → iOS → 번들 ID `com.chaitji.app`. 네이티브 앱 키를 `KAKAO_APP_KEY` 에.
4. **네이버 개발자센터** (차있지 앱) → 환경 추가 iOS → 번들 ID `com.chaitji.app`, URL Scheme `chaitji`. Client ID 는 `NAVER_LOGIN_CLIENT_ID` 에, Client Secret 은 Codemagic 환경변수 그룹 `chaitji_secrets` 의 `NAVER_LOGIN_CLIENT_SECRET` 에만.
5. **Codemagic** → 이 저장소(chaitji-ios) 추가 → 환경변수 그룹 `chaitji_secrets` 만들기 → 워크플로 `chaitji-testflight` 실행.
6. AdMob iOS 앱(~9450143162) ID 는 이미 들어가 있습니다. 출시 후 AdMob 에서 App Store 연결 + 차있지.kr 에 app-ads.txt.

## 빌드
- GitHub Actions "iOS build check": main 에 올릴 때마다 시뮬레이터용으로 컴파일만 확인합니다.
- "App Store screenshots": GoogleService-Info.plist 가 들어간 뒤 수동 실행 (앱 실행 + 화면 캡처).
- Codemagic `chaitji-testflight`: 서명 → TestFlight 업로드.

## 안드로이드와 다른 점
- 애플 로그인 추가 (심사 4.8), 마이 > 회원 탈퇴 (5.1.1)
- 주행 감지: 차 블루투스 대신 움직임 센서(자동차 이동) + 위치, 차 오디오(블루투스/CarPlay) 등록 시 연결·해제로 시작·종료
