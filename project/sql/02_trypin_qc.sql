
-- ============================================================
-- DigestLM: Trypsin Cleavage Dataset Quality Control
-- ============================================================
-- Data source: MEROPS (local MySQL database)
-- Protease: Trypsin 1 (MEROPS code: S01.151)
--
-- Objective:
-- Assess experimental cleavage records, sequence availability,
-- sequence redundancy, cleavage specificity, and sequence quality
-- before constructing a machine learning dataset.
--
-- Note:
-- These records represent reported cleavage observations.
-- They do not provide experimentally confirmed negative sites.
-- ============================================================

USE digestlm_merops;


-- ============================================================
-- 1. EXPERIMENTAL TRYPSIN CLEAVAGE RECORDS
-- ============================================================
-- Count experimental trypsin cleavage records by cleavage type.
-- Expected total: 21,777

SELECT
    cleavage_type,
    COUNT(*) AS number_of_records
FROM cleavage
WHERE code = 'S01.151'
  AND cleavage_evidence = 'experimental'
GROUP BY cleavage_type
ORDER BY number_of_records DESC;


-- ============================================================
-- 2. SUBSTRATE SEQUENCE AVAILABILITY
-- ============================================================
-- Determine how many experimental trypsin cleavage records
-- have a matching full-length substrate sequence.
--
-- Observed:
-- Total records: 21,777
-- With substrate sequence: 18,241

SELECT
    COUNT(*) AS total_trypsin_records,
    COUNT(s.uniprot_acc) AS records_with_sequence
FROM cleavage AS c
LEFT JOIN substrate AS s
    ON c.uniprot_acc = s.uniprot_acc
WHERE c.code = 'S01.151'
  AND c.cleavage_evidence = 'experimental';


-- ============================================================
-- 3. COMPLETE CLEAVAGE WINDOW AVAILABILITY
-- ============================================================
-- Count records with enough sequence context to extract
-- the eight-residue cleavage window:
--
-- P4 P3 P2 P1 | P1' P2' P3' P4'
--
-- Assumes P1 is a one-based residue position.
--
-- Observed complete windows: 18,167

SELECT
    COUNT(*) AS total_trypsin_records,
    COUNT(s.uniprot_acc) AS records_with_sequence,

    SUM(
        CASE
            WHEN s.uniprot_acc IS NOT NULL
             AND c.p1 >= 4
             AND c.p1 + 4 <= CHAR_LENGTH(s.sequence)
            THEN 1
            ELSE 0
        END
    ) AS records_with_complete_window

FROM cleavage AS c
LEFT JOIN substrate AS s
    ON c.uniprot_acc = s.uniprot_acc
WHERE c.code = 'S01.151'
  AND c.cleavage_evidence = 'experimental';


-- ============================================================
-- 4. SUBSTRATE AND SEQUENCE-WINDOW REDUNDANCY
-- ============================================================
-- Count total cleavage records, distinct substrate accessions,
-- and distinct eight-amino-acid sequence windows.
--
-- Observed:
-- Total: 18,167
-- Unique substrates: 2,877
-- Unique windows: 16,756

SELECT
    COUNT(*) AS total_records,

    COUNT(DISTINCT c.uniprot_acc)
        AS unique_substrates,

    COUNT(DISTINCT SUBSTRING(s.sequence, c.p1 - 3, 8))
        AS unique_windows

FROM cleavage AS c
JOIN substrate AS s
    ON c.uniprot_acc = s.uniprot_acc
WHERE c.code = 'S01.151'
  AND c.cleavage_evidence = 'experimental'
  AND c.p1 >= 4
  AND c.p1 + 4 <= CHAR_LENGTH(s.sequence);


-- ============================================================
-- 5. P1 AMINO ACID DISTRIBUTION
-- ============================================================
-- Examine trypsin specificity by counting the amino acid
-- immediately before each recorded cleavage bond.
--
-- Observed:
-- K: 10,174
-- R:  7,786
-- Other amino acids combined: 207

SELECT
    SUBSTRING(s.sequence, c.p1, 1) AS P1_residue,
    COUNT(*) AS cleavage_count

FROM cleavage AS c
JOIN substrate AS s
    ON c.uniprot_acc = s.uniprot_acc
WHERE c.code = 'S01.151'
  AND c.cleavage_evidence = 'experimental'
  AND c.p1 >= 4
  AND c.p1 + 4 <= CHAR_LENGTH(s.sequence)

GROUP BY P1_residue
ORDER BY cleavage_count DESC;


-- ============================================================
-- 6. INSPECTION OF NON-K/R CLEAVAGE SITES
-- ============================================================
-- Identify reported trypsin cleavage sites where the
-- P1 amino acid is neither lysine nor arginine.
--
-- These observations should be investigated rather
-- than automatically discarded.

SELECT
    c.uniprot_acc,
    c.p1,
    c.cleavage_type,
    SUBSTRING(s.sequence, c.p1 - 3, 8)
        AS cleavage_window,
    c.Ref

FROM cleavage AS c
JOIN substrate AS s
    ON c.uniprot_acc = s.uniprot_acc
WHERE c.code = 'S01.151'
  AND c.cleavage_evidence = 'experimental'
  AND c.p1 >= 4
  AND c.p1 + 4 <= CHAR_LENGTH(s.sequence)
  AND SUBSTRING(s.sequence, c.p1, 1)
      NOT IN ('K', 'R')

LIMIT 15;

-- ============================================================
-- 7. AMINO ACID SEQUENCE QUALITY CONTROL
-- ============================================================
-- Check whether all eight positions contain one of the
-- 20 standard amino acid symbols.
--
-- Observed:
-- Total windows: 18,167
-- Valid windows: 18,160
-- Invalid windows: 7

SELECT
    COUNT(*) AS total_windows,

    SUM(
        CASE
            WHEN SUBSTRING(s.sequence, c.p1 - 3, 8)
                 REGEXP '^[ACDEFGHIKLMNPQRSTVWY]{8}$'
            THEN 1
            ELSE 0
        END
    ) AS valid_windows

FROM cleavage AS c
JOIN substrate AS s
    ON c.uniprot_acc = s.uniprot_acc
WHERE c.code = 'S01.151'
  AND c.cleavage_evidence = 'experimental'
  AND c.p1 >= 4
  AND c.p1 + 4 <= CHAR_LENGTH(s.sequence);


-- ============================================================
-- 8. INSPECT INVALID SEQUENCE WINDOWS
-- ============================================================
-- Retrieve windows containing ambiguous or nonstandard
-- amino acid symbols.
--
-- Observed: 7 records containing B or Z.

SELECT
    c.uniprot_acc,
    c.p1,
    SUBSTRING(s.sequence, c.p1 - 3, 8)
        AS cleavage_window

FROM cleavage AS c
JOIN substrate AS s
    ON c.uniprot_acc = s.uniprot_acc
WHERE c.code = 'S01.151'
  AND c.cleavage_evidence = 'experimental'
  AND c.p1 >= 4
  AND c.p1 + 4 <= CHAR_LENGTH(s.sequence)
  AND SUBSTRING(s.sequence, c.p1 - 3, 8)
      NOT REGEXP '^[ACDEFGHIKLMNPQRSTVWY]{8}$';


