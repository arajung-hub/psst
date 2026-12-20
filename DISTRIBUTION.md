# 설치와 사용 안내

## 다운로드 전 확인

Psst은 Zoom의 마이크와 카메라 상태를 화면 한쪽에 띄워 주는 macOS 메뉴바 앱입니다.

Apple Silicon Mac과 macOS 13 이상을 대상으로 만든 수업용 베타입니다. Intel Mac과 Windows는 지원하지 않습니다. 다른 Mac과 Zoom 버전에서는 추가 검증 중입니다.

0.5.0부터 Developer ID 서명과 Apple 공증을 받았습니다. 다운로드한 앱이 경고 없이 바로 열립니다.

## 다운로드

[Mac용 설치 파일 (DMG, 0.5.3)](https://github.com/arajung-hub/on-air-companion/releases/download/v0.5.3/Psst-0.5.3-notarized-macOS.dmg)

[GitHub 최신 Release](https://github.com/arajung-hub/on-air-companion/releases/latest)

## 설치

1. DMG를 열고 안에 있는 Psst 앱을 Applications 폴더로 끌어 옮깁니다.
2. Finder의 응용 프로그램 폴더에서 앱을 실행합니다. DMG 안의 앱을 바로 실행하지 않습니다.
3. 예전 버전이 실행 중이면 먼저 종료합니다.

On Air Companion 0.4.7 이하를 쓰던 경우에는 예전 앱을 종료하고 지워 주세요. 이름과 서명이 바뀌어 접근성 권한을 Psst에 새로 켜야 합니다.

## 첫 실행

인터넷에서 받은 앱이라는 확인창이 나오면 **열기**를 누릅니다. ‘컴퓨터를 손상시킴’이나 ‘손상된 앱’ 경고가 나오면 실행하지 말고 [GitHub Issues](https://github.com/arajung-hub/on-air-companion/issues)에 알려 주세요.

## 접근성 권한

Zoom의 버튼 상태를 읽기 위해 이 앱의 접근성 권한이 필요합니다.

1. 시스템 설정에서 개인정보 보호 및 보안을 엽니다.
2. 손쉬운 사용(접근성) 목록에서 Psst을 찾습니다.
3. 없으면 + 버튼으로 응용 프로그램 폴더의 Psst.app을 추가합니다.
4. 이 앱의 스위치를 켜고 앱을 종료한 뒤 다시 실행합니다.

다른 앱의 권한을 바꿀 필요는 없습니다.

권한을 켰는데도 ‘권한 필요’가 표시되면 예전 복사본이 함께 실행 중인지 확인합니다. 다운로드 폴더나 프로젝트 폴더의 예전 앱을 종료하고 응용 프로그램의 설치본만 실행합니다. 앱 업데이트 후에는 이 앱의 등록을 다시 확인해야 할 수 있습니다.

## 사용

메뉴바 아이콘을 눌러 기본형 또는 동물형을 고릅니다. 동물형에서는 원하는 동물을 선택할 수 있습니다.

Zoom 데스크톱 앱에서 회의에 들어간 뒤 마이크와 카메라 상태를 바꾸면 알림창에 반영됩니다. 회의가 없으면 알림창이 숨고 메뉴바 아이콘만 남습니다. 메뉴바 앱이라 Dock에 아이콘이 계속 나타나지는 않습니다.

이 앱은 Zoom의 마이크와 카메라를 직접 켜거나 끄지 않습니다. 상태가 잘못 보이면 Zoom 자체 아이콘으로 확인해 주세요.

## 익명 통계

첫 실행에서 동의한 경우에만 앱 실행과 표시 선택 정보를 익명으로 보냅니다. 통계에 동의하지 않아도 앱을 사용할 수 있습니다.

이름, Zoom 회의 정보, 마이크와 카메라 상태, 음성과 영상은 수집하지 않습니다. 메뉴의 통계 설정에서 언제든 전송을 끌 수 있습니다. [통계 구조와 수집 범위](ANALYTICS.md)

## 문제 제보

[GitHub Issues](https://github.com/arajung-hub/on-air-companion/issues)에 사용한 macOS 버전, Mac 기종, Zoom 버전과 증상을 적어 주세요. 회의 링크, 참가자 이름이나 개인정보가 보이는 화면은 올리지 마세요.

## 개발과 배포

소스 빌드: `./scripts/build-app.sh`

현재 빌드로 DMG 만들기: `zsh ./scripts/package-beta-dmg.sh`

Developer ID 서명과 공증: `zsh scripts/sign-and-notarize.sh --run` (아래 절차)

### 서명과 공증 준비

0.5.0은 아래 절차로 서명하고 공증받았습니다(2026년 12월 20일, 팀 ZMBNP749QB).

1. 본인 Apple 계정으로 [Apple Developer Program](https://developer.apple.com/programs/enroll/)에 가입합니다. 연회비, 본인 확인, 약관 동의와 결제는 계정 소유자가 직접 진행해야 합니다.
2. 멤버십 활성화 후 [Developer ID Application 인증서](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/)를 발급하고 개인 키와 함께 Mac 키체인에 설치합니다.
3. 터미널에서 아래 명령을 직접 실행해 공증용 인증 정보를 키체인에 저장합니다. Apple 계정 암호나 앱 전용 암호를 채팅, GitHub 또는 소스 파일에 넣지 않습니다.

```bash
xcrun notarytool store-credentials on-air-companion
```

이 명령은 필요한 계정 정보를 대화형으로 묻습니다. 키체인 프로파일 이름은 별칭이며 암호가 아닙니다.

4. 인증서 이름과 프로파일 별칭을 설정하고 준비 상태만 확인합니다. 아래 인증서 이름은 예시이므로 키체인의 정확한 이름으로 바꿉니다.

```bash
OAC_SIGNING_IDENTITY='Developer ID Application: 본인 이름 (TEAM_ID)' \
OAC_NOTARY_PROFILE='on-air-companion' \
zsh scripts/sign-and-notarize.sh --check
```

5. 확인이 끝난 뒤 같은 설정으로 `--run`을 실행합니다.

```bash
OAC_SIGNING_IDENTITY='Developer ID Application: 본인 이름 (TEAM_ID)' \
OAC_NOTARY_PROFILE='on-air-companion' \
zsh scripts/sign-and-notarize.sh --run
```

이 스크립트는 실행 중인 앱이나 응용 프로그램 폴더의 앱을 변경하지 않습니다. 별도 복사본을 서명하고, Apple 공증 결과가 Accepted인 경우에만 티켓을 붙여 배포용 DMG를 만듭니다. 인증서나 인증 정보가 없으면 작업을 중단합니다. 공증이 지연되면 저장된 제출 ID로 상태를 확인하며 같은 파일을 중복 제출하지 않습니다.

0.5.0에서 서명, 공증, 스테이플, Gatekeeper 확인까지 통과했습니다. 첫 공증은 Apple 쪽에서 약 20분 걸렸습니다. 공증 통과 후에도 다른 Mac에서 새로 다운로드해 설치와 Zoom 감지를 확인해야 합니다. [Apple 공증 절차](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
