#!/usr/bin/env bash
# Oracle Cloud 무료 서버(Ubuntu ARM)에서 포트폴리오 4개를 공개 배포하는 스크립트.
# 여러 번 실행해도 안전합니다(이미 있는 것은 건너뜁니다).
set -euo pipefail

cd "$(dirname "$0")"
BASE="$(pwd)"
REPOS="$BASE/repos"
mkdir -p "$REPOS"

log() { echo "[setup] $*"; }

# ---------- 1. Docker 설치 ----------
if command -v docker >/dev/null 2>&1; then
  log "Docker 이미 설치됨: $(docker --version)"
else
  log "Docker 설치 중..."
  curl -fsSL https://get.docker.com | sudo sh
fi
sudo systemctl enable --now docker >/dev/null 2>&1 || true
if ! groups | grep -qw docker; then
  sudo usermod -aG docker "$USER" || true
  log "docker 그룹에 추가했습니다. 이 실행에서는 sudo 로 진행합니다."
fi
# 그룹 반영 전에도 동작하도록 필요하면 sudo 사용
if docker info >/dev/null 2>&1; then
  DOCKER="docker"
else
  DOCKER="sudo docker"
fi
$DOCKER compose version >/dev/null

# ---------- 2. 저장소 클론 ----------
clone() { # 이름 URL
  if [ -d "$REPOS/$1/.git" ]; then
    log "$1 이미 있음, 최신으로 당깁니다."
    git -C "$REPOS/$1" pull --ff-only || log "$1 pull 실패(로컬 변경이 있을 수 있음). 그대로 진행합니다."
  else
    log "$1 클론 중..."
    git clone --depth 1 "$2" "$REPOS/$1"
  fi
}
clone Django_lawRadar        https://github.com/kgs3770/Django_lawRadar.git
clone fastapi-finance-tracker https://github.com/kgs3770/fastapi-finance-tracker.git
clone k-vibe-pulse            https://github.com/kgs3770/k-vibe-pulse.git
clone meeting-action-tracker  https://github.com/kgs3770/meeting-action-tracker.git

# lawRadar 운영 파일 복사 (서버의 클론에만 적용, GitHub에는 올라가지 않음)
cp "$BASE/lawradar/Dockerfile.oracle"     "$REPOS/Django_lawRadar/Dockerfile.oracle"
cp "$BASE/lawradar/entrypoint.oracle.sh"  "$REPOS/Django_lawRadar/entrypoint.oracle.sh"
cp "$BASE/lawradar/settings_prod.py"      "$REPOS/Django_lawRadar/lawRadar/settings_prod.py"
chmod +x "$REPOS/Django_lawRadar/entrypoint.oracle.sh"

# ---------- 3. .env 준비 ----------
if [ ! -f "$BASE/.env" ]; then
  log ".env 생성 중 (비밀값 자동 생성)..."
  PUBLIC_IP="$(curl -fsS --max-time 5 https://ifconfig.me 2>/dev/null || true)"
  cp "$BASE/.env.example" "$BASE/.env"
  gen() { openssl rand -hex 32; }
  sed -i "s|^LAWRADAR_SECRET_KEY=.*|LAWRADAR_SECRET_KEY=$(gen)|" "$BASE/.env"
  sed -i "s|^FINANCE_SECRET_KEY=.*|FINANCE_SECRET_KEY=$(gen)|" "$BASE/.env"
  sed -i "s|^MEETING_SECRET_KEY=.*|MEETING_SECRET_KEY=$(gen)|" "$BASE/.env"
  sed -i "s|^K_VIBE_INGEST_API_KEY=.*|K_VIBE_INGEST_API_KEY=$(gen)|" "$BASE/.env"
  if [ -n "$PUBLIC_IP" ]; then
    sed -i "s|^LAWRADAR_ALLOWED_HOSTS=.*|LAWRADAR_ALLOWED_HOSTS=$PUBLIC_IP|" "$BASE/.env"
    log "서버 공인 IP($PUBLIC_IP)를 LAWRADAR_ALLOWED_HOSTS 에 넣었습니다."
  fi
  chmod 600 "$BASE/.env"
else
  log ".env 이미 있음, 그대로 사용합니다."
fi

# 필수 값 확인
missing=0
for key in LAWRADAR_SECRET_KEY LAWRADAR_ALLOWED_HOSTS FINANCE_SECRET_KEY MEETING_SECRET_KEY K_VIBE_INGEST_API_KEY; do
  if ! grep -q "^$key=.\+" "$BASE/.env"; then
    echo "[setup] .env 에 $key 값이 비어 있습니다. 채운 뒤 다시 실행하세요."
    missing=1
  fi
done
[ "$missing" -eq 0 ] || exit 1

# ---------- 4. OS 방화벽 열기 (Oracle Ubuntu 이미지의 iptables) ----------
# Oracle 콘솔의 보안 목록(Security List)에서도 8000-8003 을 열어야 합니다. README 참고.
if command -v iptables >/dev/null 2>&1; then
  for port in 8000 8001 8002 8003; do
    if ! sudo iptables -C INPUT -p tcp --dport "$port" -j ACCEPT 2>/dev/null; then
      sudo iptables -I INPUT -p tcp --dport "$port" -j ACCEPT
      log "iptables 포트 $port 열음"
    fi
  done
  if [ -d /etc/iptables ]; then
    sudo sh -c 'iptables-save > /etc/iptables/rules.v4' || true
  fi
fi

# ---------- 5. 실행 ----------
log "컨테이너 빌드 및 실행 중... (처음에는 몇 분 걸릴 수 있습니다)"
$DOCKER compose up -d --build

# K-Vibe Pulse 샘플 데이터 시드 (멱등: 이미 있으면 건너뜀)
log "K-Vibe Pulse 시드 확인 중..."
for i in $(seq 1 30); do
  if curl -fsS --max-time 3 http://127.0.0.1:8002/health >/dev/null 2>&1; then break; fi
  sleep 2
done
$DOCKER compose exec -T k-vibe-pulse python -m app.seed || log "시드 실패. 나중에 다시 실행하세요: docker compose exec k-vibe-pulse python -m app.seed"

# ---------- 6. 상태 확인 ----------
sleep 3
$DOCKER compose ps
PUBLIC_IP="$(curl -fsS --max-time 5 https://ifconfig.me 2>/dev/null || echo '서버IP')"
echo
echo "접속 주소:"
echo "  lawRadar              http://$PUBLIC_IP:8000"
echo "  Personal Finance      http://$PUBLIC_IP:8001/docs"
echo "  K-Vibe Pulse          http://$PUBLIC_IP:8002"
echo "  회의 액션아이템 추적기  http://$PUBLIC_IP:8003/docs"
echo
echo "안 열리면 Oracle 콘솔 보안 목록에서 8000-8003 포트를 열었는지 확인하세요. (README 참고)"
