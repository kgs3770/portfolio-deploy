# Oracle Cloud 무료 서버 공개 배포 가이드

포트폴리오 프로젝트 4개를 Oracle Cloud 무료 서버 한 대에 올리는 번들입니다.

| 프로젝트 | 포트 | 접속 주소 형태 |
|---|---|---|
| lawRadar (Django) | 8000 | `http://서버IP:8000` |
| Personal Finance Tracker (FastAPI) | 8001 | `http://서버IP:8001/docs` |
| K-Vibe Pulse (FastAPI) | 8002 | `http://서버IP:8002` |
| 회의 액션아이템 추적기 (FastAPI) | 8003 | `http://서버IP:8003/docs` |

## 배포 구성 아키텍처

![portfolio-deploy Oracle Cloud 4-서비스 배포 구성도](docs/portfolio_deploy_arch.png)

*Oracle Cloud 무료 서버 한 대에 4개 서비스를 배포하는 구성 — 보안 목록·iptables·Docker Compose, setup.sh 실행 순서, .env 자동 생성, 헬스체크*

## 1단계. Oracle Cloud 가입 (직접 해야 함)

1. https://www.oracle.com/cloud/free/ 에서 무료 계정을 만듭니다.
2. 카드 등록이 필요합니다. Always Free 범위 안에서는 과금이 되지 않지만, 본인 확인용으로 카드를 요구합니다.
3. **홈 리전(Home Region) 선택 주의**: 가입 때 고른 홈 리전에서만 무료 서버를 만들 수 있고, 나중에 바꿀 수 없습니다. 한국에서 접속이 빠른 **South Korea Central (Seoul)** 또는 **South Korea North (Chuncheon)** 을 고르세요. 다만 무료 ARM 서버는 리전에 따라 용량이 부족해 생성이 막힐 때가 있습니다. 그럴 땐 시간을 두고 다시 시도하거나, 다른 리전으로 새로 가입해야 할 수도 있습니다.

## 2단계. 서버(인스턴스) 생성

Oracle 콘솔에서 Compute → Instances → Create instance:

1. 이름은 아무거나 (예: `portfolio`).
2. 이미지: **Canonical Ubuntu** (22.04 또는 24.04).
3. Shape: **VM.Standard.A1.Flex**, **2 OCPU / 12GB 메모리** (Always Free 한도. 이보다 크게 만들면 무료 범위를 넘습니다).
4. SSH 키: "Generate a key pair for me"로 만들고 **개인 키(.key) 파일을 꼭 내려받아 보관**하세요. 이 키가 없으면 서버에 접속할 수 없습니다.
5. 네트워크는 기본값(Virtual cloud network 새로 만들기, 공인 IP 할당)으로 둡니다.
6. Create를 누르고 상태가 Running이 될 때까지 기다립니다. 공인 IP(Public IP)를 메모해 두세요.

## 3단계. 포트 열기 (보안 목록)

서버를 만들어도 기본 상태에서는 8000~8003 포트가 막혀 있습니다.

1. 인스턴스 상세 화면에서 Virtual Cloud Network → Subnet → Security List로 이동합니다.
2. Ingress Rules에 규칙을 추가합니다. 포트마다 하나씩, 총 4개:
   - Source CIDR: `0.0.0.0/0`
   - IP Protocol: TCP
   - Destination Port Range: `8000` (같은 방식으로 8001, 8002, 8003)

서버 안쪽 방화벽(iptables)은 `setup.sh`가 자동으로 엽니다.

## 4단계. 서버 접속 후 배포 실행

내 컴퓨터 터미널에서 (Windows는 PowerShell, 키 파일 경로와 IP는 본인 것으로 교체):

```bash
ssh -i 내려받은키.key ubuntu@서버IP
```

서버에 접속한 뒤, 이 번들을 가져와 실행합니다. 번들이 GitHub에 올라가 있지 않으므로, 우선은 이 폴더를 서버로 복사하는 방법이 필요합니다.

방법 A — 내 컴퓨터에서 복사 (번들이 있는 컴퓨터에서 실행):

```bash
scp -i 내려받은키.key -r deploy-oracle ubuntu@서버IP:~/portfolio-deploy
```

방법 B — 서버에서 직접 받기: 번들을 GitHub 저장소로 올린 뒤 서버에서 `git clone` 하세요. (아직 안 올라가 있으면 방법 A를 쓰세요.)

그다음 서버에서:

```bash
cd ~/portfolio-deploy
chmod +x setup.sh
./setup.sh
```

`setup.sh`가 하는 일: Docker 설치 → GitHub에서 프로젝트 4개 클론 → lawRadar 운영 파일 복사 → `.env` 생성(비밀값 자동 생성, 서버 IP 자동 입력) → 방화벽 열기 → 컨테이너 빌드/실행 → K-Vibe Pulse 샘플 데이터 시드 → 접속 주소 출력.

여러 번 실행해도 안전합니다. 이미 있는 것은 건너뜁니다.

## 5단계. .env 확인

`setup.sh`가 `.env`를 자동 생성하지만, 직접 확인하세요.

```bash
nano .env
```

- `LAWRADAR_ALLOWED_HOSTS`에 서버 공인 IP가 들어 있어야 합니다. 도메인을 붙이면 도메인도 쉼표로 추가하세요.
- 소셜 로그인 키(`SOCIAL_AUTH_*`)는 선택입니다. 비워 두면 lawRadar의 소셜 로그인만 동작하지 않고 나머지는 정상 동작합니다. 키를 넣으려면 각 플랫폼(카카오/구글/네이버) 개발자 콘솔에서 리다이렉트 URI를 `http://서버IP:8000/accounts/...` 형태로 등록해야 합니다.
- `.env`의 비밀값을 GitHub에 올리지 마세요.

값을 바꿨으면 다시 적용합니다.

```bash
docker compose up -d
```

## 운영 명령

서버의 `~/portfolio-deploy` 폴더에서 실행합니다.

```bash
docker compose ps                 # 상태 확인
docker compose logs -f            # 전체 로그
docker compose logs -f lawradar   # 특정 서비스 로그 (lawradar/finance/k-vibe-pulse/meeting)
docker compose restart            # 전체 재시작
docker compose down               # 중지 (데이터 볼륨은 유지됨)
./setup.sh                        # 코드 업데이트 + 재배포 (git pull 포함)
```

데이터(SQLite)는 Docker 볼륨(`lawradar-data`, `finance-data`, `k-vibe-data`, `meeting-data`)에 저장되어 컨테이너를 다시 만들어도 유지됩니다. `docker compose down -v`를 실행하면 볼륨까지 지워지니 주의하세요.

lawRadar 관리자 계정이 필요하면:

```bash
docker compose exec lawradar python manage.py createsuperuser
```

## 알아둘 점

- **도메인 + HTTPS는 다음 단계**입니다. 지금은 `http://서버IP:포트` 형태라 브라우저에 "안전하지 않음"이 뜰 수 있고, 소셜 로그인(특히 구글)은 HTTPS가 아니면 막힐 수 있습니다. 도메인을 사서 연결하고 Caddy나 nginx + Let's Encrypt를 붙이면 해결됩니다.
- lawRadar의 의안 데이터는 비어 있는 상태로 시작합니다. 데이터 파이프라인(laws-radar)은 국회 API 키와 Gemini API 키가 필요해서 이 번들에 포함하지 않았습니다.
- lawRadar 코드에 박혀 있던 SECRET_KEY는 운영에서 쓰지 않습니다. `lawradar/settings_prod.py`가 환경변수의 새 키로 덮어쓰고, `DEBUG=False`, `ALLOWED_HOSTS`도 환경변수로 받습니다. 원본 코드 수정은 서버의 클론에만 적용되며 GitHub에는 올라가지 않았습니다.
- 무료 서버는 오래 놀리면 Oracle이 회수할 수 있습니다. 가끔 접속해서 상태를 확인하세요.
- 서버를 지우거나 Always Free 한도(2 OCPU/12GB)를 넘기지 않도록 주의하세요.
