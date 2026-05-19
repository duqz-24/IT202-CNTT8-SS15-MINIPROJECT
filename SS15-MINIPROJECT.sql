CREATE DATABASE SS15;
USE SS15;

CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FULLTEXT(content)
);

CREATE TABLE comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (post_id) REFERENCES posts(post_id)
);

CREATE TABLE friends (
    user_id INT NOT NULL,
    friend_id INT NOT NULL,
    status VARCHAR(20) DEFAULT 'Pending',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, friend_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (friend_id) REFERENCES users(user_id)
);

CREATE TABLE likes (
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, post_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (post_id) REFERENCES posts(post_id)
);

CREATE TABLE post_logs (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT NOT NULL,
    post_content TEXT NOT NULL,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO users (user_id, username, password, email) VALUES 
(1, 'nguyen_van_a', 'hash_pass_1', 'anv@gmail.com'),
(2, 'tran_thi_b', 'hash_pass_2', 'btt@gmail.com'),
(3, 'le_hoang_c', 'hash_pass_3', 'clh@gmail.com');

INSERT INTO posts (post_id, user_id, content) VALUES 
(1, 1, 'Hom nay troi dep qua, di choi thoi!'),
(2, 2, 'Hoc lap trinh MySQL tai Rikkei Academy rat hay.'),
(3, 3, 'Can tim dong doi lam mini project social network.');

INSERT INTO likes (user_id, post_id) VALUES 
(1, 2),
(2, 1);

INSERT INTO comments (user_id, post_id, content) VALUES 
(1, 2, 'Chinh xac ban oi!'),
(3, 1, 'Di dau the cho di ke voi.');

INSERT INTO friends (user_id, friend_id, status) VALUES 
(1, 2, 'Accepted');

CREATE OR REPLACE VIEW view_user_info AS
SELECT user_id, username, email, created_at
FROM users;

DROP PROCEDURE IF EXISTS sp_add_user;
DELIMITER //
CREATE PROCEDURE sp_add_user(
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN
    IF EXISTS (SELECT 1 FROM users WHERE username = p_username) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Tên tài khoản đã tồn tại!';
    ELSEIF EXISTS (SELECT 1 FROM users WHERE email = p_email) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Email đăng ký đã tồn tại!';
    ELSE
        INSERT INTO users (username, password, email) 
        VALUES (p_username, p_password, p_email);
    END IF;
END //
DELIMITER ;

DROP TRIGGER IF EXISTS tg_after_like_insert;
DELIMITER //
CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN
    UPDATE posts 
    SET like_count = like_count + 1 
    WHERE post_id = NEW.post_id;
END //
DELIMITER ;

DROP TRIGGER IF EXISTS tg_after_like_delete;
DELIMITER //
CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
BEGIN
    UPDATE posts 
    SET like_count = CASE WHEN like_count > 0 THEN like_count - 1 ELSE 0 END 
    WHERE post_id = OLD.post_id;
END //
DELIMITER ;

DROP TRIGGER IF EXISTS tg_after_comment_insert;
DELIMITER //
CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN
    UPDATE posts 
    SET comment_count = comment_count + 1 
    WHERE post_id = NEW.post_id;
END //
DELIMITER ;

DROP TRIGGER IF EXISTS tg_after_comment_delete;
DELIMITER //
CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN
    UPDATE posts 
    SET comment_count = CASE WHEN comment_count > 0 THEN comment_count - 1 ELSE 0 END 
    WHERE post_id = OLD.post_id;
END //
DELIMITER ;

DROP PROCEDURE IF EXISTS sp_user_activity_report;
DELIMITER //
CREATE PROCEDURE sp_user_activity_report()
BEGIN
    SELECT 
        u.user_id,
        u.username,
        COUNT(DISTINCT p.post_id) AS total_posts,
        COUNT(DISTINCT l.post_id) AS total_likes_given,
        COUNT(DISTINCT c.comment_id) AS total_comments_made
    FROM users u
    LEFT JOIN posts p ON u.user_id = p.user_id
    LEFT JOIN likes l ON u.user_id = l.user_id
    LEFT JOIN comments c ON u.user_id = c.user_id
    GROUP BY u.user_id, u.username;
END //
DELIMITER ;

DROP PROCEDURE IF EXISTS sp_delete_user;
DELIMITER //
CREATE PROCEDURE sp_delete_user(IN p_user_id INT)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    DELETE FROM likes WHERE user_id = p_user_id;
    DELETE FROM likes WHERE post_id IN (SELECT post_id FROM posts WHERE user_id = p_user_id);
    
    DELETE FROM comments WHERE user_id = p_user_id;
    DELETE FROM comments WHERE post_id IN (SELECT post_id FROM posts WHERE user_id = p_user_id);
    
    DELETE FROM friends WHERE user_id = p_user_id OR friend_id = p_user_id;
    
    DELETE FROM posts WHERE user_id = p_user_id;
    
    DELETE FROM users WHERE user_id = p_user_id;

    COMMIT;
END //
DELIMITER ;

DROP TRIGGER IF EXISTS tg_before_friend_insert;
DELIMITER //
CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT ON friends
FOR EACH ROW
BEGIN
    IF NEW.user_id = NEW.friend_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Không thể tự kết bạn với chính mình!';
    END IF;

    IF EXISTS (SELECT 1 FROM friends WHERE user_id = NEW.user_id AND friend_id = NEW.friend_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Mối quan hệ kết bạn này đã tồn tại!';
    END IF;

    IF EXISTS (SELECT 1 FROM friends WHERE user_id = NEW.friend_id AND friend_id = NEW.user_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Lời mời kết bạn đảo chiều đang chờ xử lý hoặc đã tồn tại!';
    END IF;
END //
DELIMITER ;