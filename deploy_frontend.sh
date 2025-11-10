#!/bin/bash

# 通讯录前端一键部署脚本（Docker + Nginx）
# 功能：检测公网IP，检测后端服务，构建并启动 Docker 容器

set -e  # 遇到错误立即退出

echo "=========================================="
echo "通讯录前端部署脚本 (Docker + Nginx)"
echo "=========================================="

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 获取脚本所在目录
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$SCRIPT_DIR"

# 配置
BACKEND_PORT=5000
FRONTEND_PORT=80
CONTAINER_NAME="contacts-frontend"
IMAGE_NAME="contacts-frontend"
BACKEND_TIMEOUT=30  # 等待后端启动的超时时间（秒）

# 检测公网 IP 地址
get_public_ip() {
    echo -e "${GREEN}[1/5] 检测公网 IP 地址...${NC}"
    
    # 尝试多个服务获取公网 IP
    PUBLIC_IP=""
    
    # 方法1: ipify
    PUBLIC_IP=$(curl -s https://api.ipify.org 2>/dev/null || echo "")
    
    # 方法2: ifconfig.me (备用)
    if [ -z "$PUBLIC_IP" ]; then
        PUBLIC_IP=$(curl -s https://ifconfig.me 2>/dev/null || echo "")
    fi
    
    # 方法3: icanhazip.com (备用)
    if [ -z "$PUBLIC_IP" ]; then
        PUBLIC_IP=$(curl -s https://icanhazip.com 2>/dev/null || echo "")
    fi
    
    # 方法4: 从本地网络接口获取（如果以上都失败）
    if [ -z "$PUBLIC_IP" ]; then
        PUBLIC_IP=$(hostname -I | awk '{print $1}' 2>/dev/null || echo "")
        echo -e "${YELLOW}无法获取公网 IP，使用本地 IP: $PUBLIC_IP${NC}"
    fi
    
    if [ -z "$PUBLIC_IP" ]; then
        echo -e "${RED}错误: 无法获取 IP 地址${NC}"
        read -p "请输入服务器公网 IP 地址: " PUBLIC_IP
    else
        echo -e "${GREEN}✓ 检测到公网 IP: $PUBLIC_IP${NC}"
    fi
    
    export PUBLIC_IP
}

# 检测 Docker 是否安装
check_docker() {
    echo -e "${GREEN}[2/5] 检测 Docker 环境...${NC}"
    
    if ! command -v docker &> /dev/null; then
        echo -e "${YELLOW}Docker 未安装，开始安装...${NC}"
        
        # 检测系统类型并安装 Docker
        if [ -f /etc/os-release ]; then
            . /etc/os-release
            OS=$ID
        else
            echo -e "${RED}无法检测操作系统类型${NC}"
            exit 1
        fi
        
        case $OS in
            ubuntu|debian)
                # 安装 Docker
                curl -fsSL https://get.docker.com -o get-docker.sh
                sudo sh get-docker.sh
                sudo usermod -aG docker $USER
                rm get-docker.sh
                ;;
            centos|rhel|fedora)
                sudo yum install -y docker
                sudo systemctl start docker
                sudo systemctl enable docker
                sudo usermod -aG docker $USER
                ;;
            *)
                echo -e "${RED}不支持的操作系统: $OS${NC}"
                echo "请手动安装 Docker 后重新运行此脚本"
                exit 1
                ;;
        esac
        
        echo -e "${YELLOW}Docker 安装完成，请重新登录或运行: newgrp docker${NC}"
        echo -e "${YELLOW}然后重新运行此脚本${NC}"
        exit 0
    fi
    
    # 检查 Docker 服务是否运行
    if ! sudo systemctl is-active --quiet docker; then
        echo -e "${YELLOW}启动 Docker 服务...${NC}"
        sudo systemctl start docker
    fi
    
    echo -e "${GREEN}✓ Docker 已安装并运行${NC}"
}

# 检测后端服务是否启动
check_backend() {
    echo -e "${GREEN}[3/5] 检测后端服务...${NC}"
    
    BACKEND_URL="http://localhost:$BACKEND_PORT"
    BACKEND_API_URL="$BACKEND_URL/api/contacts"
    
    echo -e "${BLUE}检查后端服务: $BACKEND_URL${NC}"
    
    # 等待后端启动
    COUNTER=0
    while [ $COUNTER -lt $BACKEND_TIMEOUT ]; do
        if curl -s -f "$BACKEND_API_URL" > /dev/null 2>&1; then
            echo -e "${GREEN}✓ 后端服务运行正常${NC}"
            return 0
        fi
        
        echo -e "${YELLOW}等待后端服务启动... ($COUNTER/$BACKEND_TIMEOUT 秒)${NC}"
        sleep 2
        COUNTER=$((COUNTER + 2))
    done
    
    echo -e "${RED}✗ 后端服务未启动或无法访问${NC}"
    echo -e "${YELLOW}请先运行后端部署脚本，或确保后端服务在端口 $BACKEND_PORT 上运行${NC}"
    echo ""
    echo "你可以："
    echo "1. 运行后端部署脚本: cd ../Back-end-Separation-Contacts-Programming && ./deploy_backend.sh"
    echo "2. 手动启动后端服务"
    echo "3. 继续部署前端（后端地址将在运行时配置）"
    echo ""
    read -p "是否继续部署前端? (y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
}

# 修改前端代码中的后端地址
update_frontend_config() {
    echo -e "${GREEN}[4/5] 更新前端配置...${NC}"
    
    BACKEND_URL="http://$PUBLIC_IP:$BACKEND_PORT"
    
    echo -e "${BLUE}后端地址: $BACKEND_URL${NC}"
    
    # 创建配置注入脚本（将在 HTML 中注入）
    cat > config_inject.js << EOF
// 自动注入的配置（部署时生成）
window.BACKEND_URL = '$BACKEND_URL';
window.API_BASE_URL = '$BACKEND_URL/api';
EOF
    
    # 在 HTML 文件头部注入配置脚本
    if ! grep -q "config_inject.js" indext.html; then
        echo -e "${YELLOW}注入配置脚本到 HTML...${NC}"
        # 在 </head> 之前插入配置脚本
        sed -i.bak "/<\/head>/i\\
    <script src=\"/config_inject.js\"><\/script>
" indext.html
    fi
    
    echo -e "${GREEN}✓ 前端配置已更新${NC}"
}

# 构建并启动 Docker 容器
build_and_start() {
    echo -e "${GREEN}[5/5] 构建并启动 Docker 容器...${NC}"
    
    # 停止并删除现有容器（如果存在）
    if [ "$(sudo docker ps -aq -f name=$CONTAINER_NAME)" ]; then
        echo -e "${YELLOW}停止现有容器...${NC}"
        sudo docker stop $CONTAINER_NAME > /dev/null 2>&1 || true
        sudo docker rm $CONTAINER_NAME > /dev/null 2>&1 || true
    fi
    
    # 删除现有镜像（如果存在）
    if [ "$(sudo docker images -q $IMAGE_NAME)" ]; then
        echo -e "${YELLOW}删除现有镜像...${NC}"
        sudo docker rmi $IMAGE_NAME > /dev/null 2>&1 || true
    fi
    
    # 确保配置文件存在
    if [ ! -f "config_inject.js" ]; then
        echo -e "${YELLOW}创建默认配置文件...${NC}"
        cat > config_inject.js << EOF
// 自动注入的配置
window.BACKEND_URL = 'http://$PUBLIC_IP:$BACKEND_PORT';
window.API_BASE_URL = 'http://$PUBLIC_IP:$BACKEND_PORT/api';
EOF
    fi
    
    # 构建 Docker 镜像
    echo -e "${BLUE}构建 Docker 镜像...${NC}"
    sudo docker build -t $IMAGE_NAME .
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Docker 镜像构建成功${NC}"
    else
        echo -e "${RED}✗ Docker 镜像构建失败${NC}"
        exit 1
    fi
    
    # 启动容器
    echo -e "${BLUE}启动 Docker 容器...${NC}"
    sudo docker run -d \
        --name $CONTAINER_NAME \
        -p $FRONTEND_PORT:80 \
        --restart unless-stopped \
        -e BACKEND_URL=http://$PUBLIC_IP:$BACKEND_PORT \
        $IMAGE_NAME
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Docker 容器启动成功${NC}"
    else
        echo -e "${RED}✗ Docker 容器启动失败${NC}"
        exit 1
    fi
    
    # 等待容器启动
    sleep 2
    
    # 检查容器状态
    if sudo docker ps | grep -q $CONTAINER_NAME; then
        echo -e "${GREEN}✓ 容器运行正常${NC}"
    else
        echo -e "${RED}✗ 容器启动失败，查看日志:${NC}"
        sudo docker logs $CONTAINER_NAME
        exit 1
    fi
}

# 显示部署信息
show_info() {
    echo ""
    echo "=========================================="
    echo -e "${GREEN}部署完成！${NC}"
    echo "=========================================="
    echo ""
    echo -e "${BLUE}访问信息:${NC}"
    echo -e "  前端地址: ${GREEN}http://$PUBLIC_IP${NC}"
    echo -e "  后端地址: ${GREEN}http://$PUBLIC_IP:$BACKEND_PORT${NC}"
    echo -e "  API 地址: ${GREEN}http://$PUBLIC_IP:$BACKEND_PORT/api/contacts${NC}"
    echo ""
    echo -e "${BLUE}管理命令:${NC}"
    echo "  查看容器日志: sudo docker logs -f $CONTAINER_NAME"
    echo "  停止容器: sudo docker stop $CONTAINER_NAME"
    echo "  启动容器: sudo docker start $CONTAINER_NAME"
    echo "  重启容器: sudo docker restart $CONTAINER_NAME"
    echo "  删除容器: sudo docker rm -f $CONTAINER_NAME"
    echo ""
}

# 主函数
main() {
    get_public_ip
    check_docker
    check_backend
    update_frontend_config
    build_and_start
    show_info
}

# 运行主函数
main

