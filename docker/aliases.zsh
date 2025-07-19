############################ Docker Configuration ############################

# Docker aliases (conditional loading)
if (( ${+commands[docker]} )); then
  # Core Docker operations
  alias d='docker'
  alias di='docker images'
  alias dps='docker ps'
  alias dpsa='docker ps -a'
  alias dpl='docker pull'
  alias dph='docker push'
  alias drm='docker rm'
  alias drmi='docker rmi'
  alias drmf='docker rm -f'
  # Safe container and image removal functions
  drm-all() {
    local containers=$(docker ps -aq)
    if [[ -n "$containers" ]]; then
      echo "Removing ${#${(f)containers}} containers..."
      docker rm $containers
    else
      echo "No containers to remove"
    fi
  }
  
  drmi-all() {
    local images=$(docker images -q)
    if [[ -n "$images" ]]; then
      echo "Removing ${#${(f)images}} images..."
      docker rmi $images
    else
      echo "No images to remove"
    fi
  }
  
  # Container operations
  alias drun='docker run -it --rm'
  alias dexec='docker exec -it'
  alias dlogs='docker logs -f'
  alias dinspect='docker inspect'
  alias dstop='docker stop'
  alias dkill='docker kill'
  # Safe stop all containers function
  dstop-all() {
    local containers=$(docker ps -q)
    if [[ -n "$containers" ]]; then
      echo "Stopping ${#${(f)containers}} running containers..."
      docker stop $containers
    else
      echo "No running containers to stop"
    fi
  }
  
  # Network and volume operations
  alias dnet='docker network ls'
  alias dvol='docker volume ls'
  alias dvol-prune='docker volume prune -f'
  
  # Image operations
  alias dbuild='docker build'
  alias dtag='docker tag'
  alias dhist='docker history'
  alias dsave='docker save'
  alias dload='docker load'
  
  # System operations
  alias dinfo='docker info'
  alias dversion='docker version'
  alias dsystem='docker system df'
  alias dprune='docker system prune -f'
  alias dprune-all='docker system prune -af --volumes'
  
  # Docker Compose operations
  if (( ${+commands[docker-compose]} )) || docker compose version &>/dev/null; then
    alias dc='docker compose'
    alias dcu='docker compose up -d'
    alias dcd='docker compose down'
    alias dcr='docker compose restart'
    alias dcl='docker compose logs -f'
    alias dcps='docker compose ps'
    alias dcpull='docker compose pull'
    alias dcbuild='docker compose build'
    alias dcup='docker compose up'
    alias dcdown='docker compose down --volumes'
  fi
  
  # Docker Buildx operations
  if docker buildx version &>/dev/null; then
    alias dbx='docker buildx'
    alias dbxb='docker buildx build'
    alias dbxls='docker buildx ls'
    alias dbxuse='docker buildx use'
    alias dbxcreate='docker buildx create'
    alias dbxrm='docker buildx rm'
    alias dbxprune='docker buildx prune -f'
  fi
  
  # Cleanup function for integration with master update
  dockerU() {
    echo "Cleaning Docker cache and unused resources..."
    # Validate Docker daemon is running before cleanup
    if ! docker info >/dev/null 2>&1; then
      echo "Docker daemon not running, skipping cleanup"
      return 0
    fi
    docker system prune -f --volumes 2>/dev/null || true
    docker builder prune -f 2>/dev/null || true
    docker image prune -f 2>/dev/null || true
    echo "Docker cleanup completed"
  }
fi