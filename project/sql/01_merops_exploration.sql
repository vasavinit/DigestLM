-- ============================================================
-- DigestLM: MEROPS Database Exploration
-- ============================================================
-- Database: digestlm_merops
-- Source: MEROPS (meropsweb121.tar.gz)
--
-- Objective:
-- Explore the database contents and examine the distribution
-- of experimental evidence and cleavage classifications.
-- ============================================================

USE digestlm_merops;


-- 1. Count substrate protein records
SELECT COUNT(*) AS total_substrates
FROM substrate;


-- 2. Count cleavage records
SELECT COUNT(*) AS total_cleavages
FROM cleavage;


-- 3. Count Substrate_search records
SELECT COUNT(*) AS total_substrate_search_records
FROM Substrate_search;


-- 4. Distribution of experimental and theoretical observations
SELECT
    cleavage_evidence,
    COUNT(*) AS number_of_records
FROM cleavage
GROUP BY cleavage_evidence;


-- 5. Distribution of cleavage types
SELECT
    cleavage_type,
    COUNT(*) AS number_of_records
FROM cleavage
GROUP BY cleavage_type
ORDER BY number_of_records DESC;
