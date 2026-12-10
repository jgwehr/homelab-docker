docker exec -i paperless_db mariadb -u root -p'<root_password>' -e "
CREATE USER 'databasus_ro'@'%' IDENTIFIED BY '<strong_password>';
GRANT SELECT, SHOW VIEW, EVENT, TRIGGER ON <your_database>.* TO 'databasus_ro'@'%';
FLUSH PRIVILEGES;
"