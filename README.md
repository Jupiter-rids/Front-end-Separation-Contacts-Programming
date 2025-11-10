# 通讯录前端（静态站点 + Nginx + Docker）

纯前端（原生 HTML + Vue3 + Axios）项目，通过调用后端 API（Flask）实现通讯录管理。

- 运行方式：静态页面（Nginx 托管）
- 部署方式：Docker 容器（Nginx）
- 默认端口：80

## 目录结构

```
Front-end-Separation-Contacts-Programming/
├─ deploy_frontend.sh      # 一键部署脚本（Ubuntu）
├─ Dockerfile              # 前端镜像构建配置
├─ nginx.conf              # Nginx 站点配置（含 /api 代理）
├─ indext.html             # 主页面
└─ test_api.html           # API 连通性测试页
```

## 本地预览（临时）

直接双击打开 `indext.html` 即可预览，但 API 需指向可访问的后端地址。

## 一键部署（Ubuntu 云服务器）

脚本会：检测公网 IP → 检测/安装 Docker → 检测后端是否可用 → 注入后端地址 → 构建并启动容器。

```bash
cd Front-end-Separation-Contacts-Programming
chmod +x deploy_frontend.sh
./deploy_frontend.sh
```

部署完成后：
- 前端地址：http://<服务器IP>
- API 代理：通过 Nginx 反向代理 `/api` 到后端（默认 http://<服务器IP>:5000）

> 开放端口：请在云厂商与服务器防火墙放行 80/tcp。

## 与后端联动说明

- `deploy_frontend.sh` 会自动探测后端是否在 `http://localhost:5000` 启动
- 如果你将后端部署在其他主机/端口，脚本会在构建前生成 `config_inject.js` 注入到 HTML：
  ```js
  window.BACKEND_URL = 'http://<公网IP>:5000'
  window.API_BASE_URL = 'http://<公网IP>:5000/api'
  ```
- 页面里使用：
  ```js
  // indext.html / test_api.html 中
  const API_BASE_URL = window.BACKEND_URL
    ? `${window.BACKEND_URL}/api`
    : (window.location.hostname === 'localhost' || window.location.hostname === '127.0.0.1'
        ? 'http://localhost:5000/api'
        : `http://${window.location.hostname}:5000/api`);
  ```

## 部署为对外网站的步骤

1) 放行 `80/tcp`（以及日后 `443/tcp`）
2) 运行部署脚本：
   ```bash
   cd Front-end-Separation-Contacts-Programming
   ./deploy_frontend.sh
   ```
3) 访问 `http://IP` 即可


## 常用管理命令

```bash
# 查看容器
sudo docker ps

# 查看日志
sudo docker logs -f contacts-frontend

# 停止/启动/重启
sudo docker stop contacts-frontend
sudo docker start contacts-frontend
sudo docker restart contacts-frontend

# 重新部署（删除容器与镜像后再运行脚本）
sudo docker rm -f contacts-frontend || true
sudo docker rmi contacts-frontend || true
./deploy_frontend.sh
```

## 故障排查

- 前端能打开但数据不显示：
  - 检查后端是否运行：`curl http://localhost:5000/api/contacts`
  - 检查 Nginx 代理 `/api` 是否可用
  - 检查浏览器控制台的网络请求与 CORS 错误

- Docker 未安装或服务未启动：
  - 脚本会尝试自动安装并启动
  - 也可手动：`sudo systemctl start docker`

- 想用 `index.html` 作为首页：
  - 将 `indext.html` 重命名为 `index.html`
  - 同步修改 Dockerfile 中的复制命令


