For mounting file, be careful on selinux
chcon -Rt container_file_t ./data

chcon -Rt container_file_t ./nginx/nginx.conf
