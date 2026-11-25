## Run invidual containers for nginx , jenkins , Mysql , phpmyadmin, mariadb in docker 

```bash
docker-compose --version
docker run --name=web -P -d nginx:latest
docker ps 
docker inspect e51f4eef43cf
```

### nginx as container
```bash
docker run --name=web -P -d  nginx:latest 
```

### change file inside container
```bash
docker exec -it web bash
=>	cd /usr/share/nginx/html
=>	apt update
=>	apt install vim
=>	vim index.html -- do some changes
```

### 