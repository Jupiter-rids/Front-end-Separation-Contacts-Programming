# 使用官方 Nginx 镜像作为基础镜像
FROM nginx:alpine

# 设置工作目录
WORKDIR /usr/share/nginx/html

# 复制前端文件到 Nginx 默认目录
COPY indext.html /usr/share/nginx/html/index.html
COPY test_api.html /usr/share/nginx/html/test_api.html

# 复制配置文件（部署脚本会确保此文件存在）
COPY config_inject.js /usr/share/nginx/html/config_inject.js

# 复制 Nginx 配置文件
COPY nginx.conf /etc/nginx/conf.d/default.conf

# 暴露 80 端口
EXPOSE 80

# 启动 Nginx
CMD ["nginx", "-g", "daemon off;"]

