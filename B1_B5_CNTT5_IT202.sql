CREATE database B1_SS13;
USE B1_SS13;

CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at DATE,
    follower_count INT DEFAULT 0,
    post_count INT DEFAULT 0
);

CREATE TABLE posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    content TEXT,
    created_at DATETIME,
    like_count INT DEFAULT 0,
    
    CONSTRAINT fk_posts_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
    ON DELETE CASCADE
);


INSERT INTO users (username, email, created_at) VALUES
('alice', 'alice@example.com', '2025-01-01'),
('bob', 'bob@example.com', '2025-01-02'),
('charlie', 'charlie@example.com', '2025-01-03');

DELIMITER $$

CREATE TRIGGER tg_increase_post_count
AFTER INSERT ON posts
FOR EACH ROW
BEGIN
    UPDATE users
    SET post_count = post_count + 1
    WHERE user_id = NEW.user_id;
END$$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_decrease_post_count
AFTER DELETE ON posts
FOR EACH ROW
BEGIN
    UPDATE users
    SET post_count = post_count - 1
    WHERE user_id = OLD.user_id;
END$$

DELIMITER ;

INSERT INTO posts (user_id, content, created_at) VALUES
(1, 'Hello world from Alice!', '2025-01-10 10:00:00'),
(1, 'Second post by Alice', '2025-01-10 12:00:00'),
(2, 'Bob first post', '2025-01-11 09:00:00'),
(3, 'Charlie sharing thoughts', '2025-01-12 15:00:00');
SELECT * FROM users;

DELETE FROM posts
WHERE post_id = 2;


-- Bài 2
ALTER TABLE likes ADD CONSTRAINT uq_user_post UNIQUE (user_id, post_id);

INSERT INTO likes (user_id, post_id, liked_at) VALUES
(2, 1, '2025-01-10 11:00:00'),
(3, 1, '2025-01-10 13:00:00'),
(1, 3, '2025-01-11 10:00:00'),
(3, 4, '2025-01-12 16:00:00');

DELIMITER $$

CREATE TRIGGER tg_increase_like_count
AFTER INSERT ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;
END$$

CREATE TRIGGER tg_decrease_like_count
AFTER DELETE ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count = like_count - 1
    WHERE post_id = OLD.post_id;
END$$

DELIMITER ;

CREATE OR REPLACE VIEW user_statistics AS
SELECT
    u.user_id,
    u.username,
    u.post_count,
    COALESCE(SUM(p.like_count), 0) AS total_likes
FROM users u
LEFT JOIN posts p
    ON p.user_id = u.user_id
GROUP BY
    u.user_id, u.username, u.post_count;

INSERT INTO likes (user_id, post_id, liked_at)
VALUES (2, 4, NOW());

SELECT * FROM posts WHERE post_id = 4;

SELECT * FROM user_statistics;

DELETE FROM likes
WHERE user_id = 2 AND post_id = 4;

SELECT * FROM posts WHERE post_id = 4;

SELECT * FROM user_statistics;

-- Bài 3
ALTER TABLE likes
ADD CONSTRAINT uq_user_post UNIQUE (user_id, post_id);

DELIMITER $$

CREATE TRIGGER tg_likes_block_self_like
BEFORE INSERT ON likes
FOR EACH ROW
BEGIN
    DECLARE v_owner INT;

    -- Lấy chủ bài đăng
    SELECT user_id INTO v_owner
    FROM posts
    WHERE post_id = NEW.post_id;

    IF v_owner = NEW.user_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Không được phép like bài đăng của chính mình!';
    END IF;
END$$

DELIMITER ;


DELIMITER $$

CREATE TRIGGER tg_likes_ai_inc_like_count
AFTER INSERT ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;
END$$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_likes_ad_dec_like_count
AFTER DELETE ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count = like_count - 1
    WHERE post_id = OLD.post_id;
END$$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_likes_bu_block_self_like
BEFORE UPDATE ON likes
FOR EACH ROW
BEGIN
    DECLARE v_owner INT;

    -- Chỉ cần kiểm tra nếu có khả năng self-like (đổi post_id hoặc user_id)
    IF (NEW.post_id <> OLD.post_id) OR (NEW.user_id <> OLD.user_id) THEN
        SELECT user_id INTO v_owner
        FROM posts
        WHERE post_id = NEW.post_id;

        IF v_owner = NEW.user_id THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Không được phép like bài đăng của chính mình!';
        END IF;
    END IF;
END$$

DELIMITER ;

SELECT post_id, user_id AS owner_user, like_count FROM posts ORDER BY post_id;

DROP TRIGGER IF EXISTS tg_likes_block_self_like;
DROP TRIGGER IF EXISTS tg_likes_ai_inc_like_count;
DROP TRIGGER IF EXISTS tg_likes_ad_dec_like_count;
DROP TRIGGER IF EXISTS tg_likes_bu_block_self_like;
DROP TRIGGER IF EXISTS tg_likes_au_adjust_like_count;

-- Bài 4
CREATE TABLE post_history (
    history_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT NOT NULL,
    old_content TEXT,
    new_content TEXT,
    changed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    changed_by_user_id INT,

    CONSTRAINT fk_history_post
        FOREIGN KEY (post_id) REFERENCES posts(post_id)
        ON DELETE CASCADE
);

DROP TRIGGER IF EXISTS tg_posts_log_before_update;

DELIMITER $$

CREATE TRIGGER tg_posts_log_before_update
BEFORE UPDATE ON posts
FOR EACH ROW
BEGIN
    -- Chỉ log khi content thật sự thay đổi (kể cả NULL)
    IF NOT (NEW.content <=> OLD.content) THEN
        INSERT INTO post_history (post_id, old_content, new_content, changed_at, changed_by_user_id)
        VALUES (OLD.post_id, OLD.content, NEW.content, NOW(), OLD.user_id);
    END IF;
END$$

DELIMITER ;


SELECT post_id, user_id, content FROM posts ORDER BY post_id;

UPDATE posts
SET content = 'Nội dung đã chỉnh sửa lần 1'
WHERE post_id = 1;


UPDATE posts
SET content = 'Nội dung đã chỉnh sửa lần 2'
WHERE post_id = 1;

SELECT
    history_id,
    post_id,
    old_content,
    new_content,
    changed_at,
    changed_by_user_id
FROM post_history
ORDER BY history_id;

INSERT INTO likes (user_id, post_id, liked_at)
VALUES (2, 1, NOW());

SELECT post_id, like_count FROM posts WHERE post_id = 1;

UPDATE posts
SET content = CONCAT(content, ' (edit)')
WHERE post_id = 1;

SELECT post_id, like_count, content FROM posts WHERE post_id = 1;

-- Bài 5
DROP PROCEDURE IF EXISTS add_user;

DELIMITER $$

CREATE PROCEDURE add_user(
    IN p_username VARCHAR(50),
    IN p_email VARCHAR(100),
    IN p_created_at DATE
)
BEGIN
    INSERT INTO users(username, email, created_at)
    VALUES (p_username, p_email, p_created_at);
END$$

DELIMITER ;

DROP TRIGGER IF EXISTS tg_users_validate_input;

DELIMITER $$

CREATE TRIGGER tg_users_validate_input
BEFORE INSERT ON users
FOR EACH ROW
BEGIN
    IF NEW.email NOT LIKE '%@%.%' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Email không hợp lệ!';
    END IF;

    IF NEW.username NOT REGEXP '^[A-Za-z0-9_]+$' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Username chỉ được chứa chữ cái, số và dấu gạch dưới (_)!';
    END IF;
END$$

DELIMITER ;

CALL add_user('user_test_01', 'test01@gmail.com', '2025-01-15');

SELECT * FROM users;

