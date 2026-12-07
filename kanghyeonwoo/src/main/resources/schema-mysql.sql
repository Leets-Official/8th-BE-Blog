-- MySQL 8.4 version of schema-h2.sql. Times are stored as UTC DATETIME(6),
-- the JDBC URL pins the session time zone to UTC so instants round-trip unchanged.
CREATE TABLE IF NOT EXISTS search_keywords (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    normalized_keyword VARCHAR(100) NOT NULL UNIQUE,
    suggestible BOOLEAN NOT NULL DEFAULT FALSE,
    created_at DATETIME(6) NOT NULL
);
CREATE TABLE IF NOT EXISTS search_events (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    keyword_id BIGINT NOT NULL,
    searched_at DATETIME(6) NOT NULL,
    CONSTRAINT fk_search_event_keyword FOREIGN KEY (keyword_id) REFERENCES search_keywords(id),
    INDEX idx_search_event_keyword_time (keyword_id, searched_at),
    INDEX idx_search_event_time_keyword (searched_at, keyword_id)
);
CREATE TABLE IF NOT EXISTS search_dedup_states (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    keyword_id BIGINT NOT NULL,
    session_key VARCHAR(100) NOT NULL,
    last_counted_at DATETIME(6) NOT NULL,
    CONSTRAINT fk_search_dedup_keyword FOREIGN KEY (keyword_id) REFERENCES search_keywords(id),
    UNIQUE (keyword_id, session_key)
);
CREATE TABLE IF NOT EXISTS search_keyword_buckets (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    keyword_id BIGINT NOT NULL,
    bucket_start DATETIME(6) NOT NULL,
    search_count BIGINT NOT NULL CHECK (search_count >= 0),
    CONSTRAINT fk_search_bucket_keyword FOREIGN KEY (keyword_id) REFERENCES search_keywords(id),
    UNIQUE (keyword_id, bucket_start),
    INDEX idx_search_bucket_time_keyword (bucket_start, keyword_id)
);
CREATE TABLE IF NOT EXISTS search_post_projections (
    post_id BIGINT PRIMARY KEY,
    title VARCHAR(150) NOT NULL,
    normalized_title VARCHAR(450) NOT NULL,
    author_id BIGINT NOT NULL,
    created_at DATETIME(6) NOT NULL,
    visible BOOLEAN NOT NULL,
    INDEX idx_search_post_projection_visible_created (visible, created_at, post_id)
);
