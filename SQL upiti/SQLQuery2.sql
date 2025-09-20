-- =====================================================
-- H2 TESTING: Denormalizacija vs. Normalizacija
-- =====================================================
use StackOverflow2013;
-- Uključi statistike za mjerenje performansi
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

use StackOverflow2013;

-- =====================================================
-- H2 TESTING: Denormalizacija vs. Normalizacija
-- =====================================================

SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

-- =====================================================
-- 1. Kreiranje denormalizovane tabele (MV)
-- =====================================================
IF OBJECT_ID('dbo.PostDetails_MV','U') IS NOT NULL
    DROP TABLE dbo.PostDetails_MV;
GO

CREATE TABLE dbo.PostDetails_MV(
    PostId       INT NOT NULL PRIMARY KEY,
    Title        NVARCHAR(250),
    CreationDate DATETIME2,
    Score        INT,
    ViewCount    INT,
    CommentCount INT,
    AnswerCount  INT,
    UserId       INT,
    DisplayName  NVARCHAR(100),
    Reputation   INT,
    Location     NVARCHAR(100),
    VoteCount    INT,
    CommentTotal INT
);
GO

-- =====================================================
-- 2. Punjenje tabele (REFRESH)
-- =====================================================
TRUNCATE TABLE dbo.PostDetails_MV;

INSERT INTO dbo.PostDetails_MV
SELECT 
    p.Id,
    p.Title,
    p.CreationDate,
    p.Score,
    p.ViewCount,
    p.CommentCount,
    p.AnswerCount,
    u.Id,
    u.DisplayName,
    u.Reputation,
    u.Location,
    (SELECT COUNT(*) FROM dbo.Votes v WHERE v.PostId = p.Id),
    (SELECT COUNT(*) FROM dbo.Comments c WHERE c.PostId = p.Id)
FROM dbo.Posts p
JOIN dbo.Users u ON p.OwnerUserId = u.Id;
GO

CREATE NONCLUSTERED INDEX IX_PostDetails_UserId ON dbo.PostDetails_MV(UserId);
CREATE NONCLUSTERED INDEX IX_PostDetails_CreationDate ON dbo.PostDetails_MV(CreationDate);
CREATE NONCLUSTERED INDEX IX_PostDetails_Location ON dbo.PostDetails_MV(Location);
GO

-- =====================================================
-- 3. Test upiti
-- =====================================================


-- Q1: Top korisnici po engagementu
-- Neoptimizovano
DECLARE @TopN INT = 20;

SELECT TOP (@TopN) 
    u.Id, 
    u.DisplayName,
    COUNT(p.Id) AS PostCount,
    COUNT(c.Id) AS CommentCount,
    COUNT(v.Id) AS VoteCount,
    (COUNT(p.Id) + COUNT(c.Id) + COUNT(v.Id)) AS Engagement
FROM dbo.Users u
LEFT JOIN dbo.Posts p ON u.Id = p.OwnerUserId
LEFT JOIN dbo.Comments c ON c.PostId = p.Id
LEFT JOIN dbo.Votes v ON v.PostId = p.Id
WHERE u.Reputation > 1000
GROUP BY u.Id, u.DisplayName
ORDER BY Engagement DESC;
GO

-- Optimizovano
DECLARE @TopN INT = 20;

SELECT TOP (@TopN)
    UserId,
    DisplayName,
    COUNT(PostId) AS PostCount,
    SUM(CommentTotal) AS CommentCount,
    SUM(VoteCount) AS VoteCount,
    (COUNT(PostId) + SUM(CommentTotal) + SUM(VoteCount)) AS Engagement
FROM dbo.PostDetails_MV
WHERE Reputation > 1000
GROUP BY UserId, DisplayName
ORDER BY Engagement DESC;


-- Q2: Najviše komentirani postovi
-- Neoptimizovano
SELECT TOP 20 p.Id, p.Title, COUNT(c.Id) AS CommentCount
FROM dbo.Posts p
JOIN dbo.Comments c ON c.PostId = p.Id
GROUP BY p.Id, p.Title
ORDER BY CommentCount DESC;
GO

-- Optimizovano
SELECT TOP 20 PostId, Title, CommentTotal
FROM dbo.PostDetails_MV
ORDER BY CommentTotal DESC;
GO


-- Q3: Ukupni glasovi po korisniku
-- Neoptimizovano
SELECT u.Id, u.DisplayName, COUNT(v.Id) AS TotalVotes
FROM dbo.Users u
JOIN dbo.Posts p ON u.Id = p.OwnerUserId
JOIN dbo.Votes v ON v.PostId = p.Id
GROUP BY u.Id, u.DisplayName
ORDER BY TotalVotes DESC;
GO

-- Optimizovano
SELECT UserId, DisplayName, SUM(VoteCount) AS TotalVotes
FROM dbo.PostDetails_MV
GROUP BY UserId, DisplayName
ORDER BY TotalVotes DESC;
GO


-- Q4: Prosječni Score po korisniku
-- Neoptimizovano
SELECT TOP 20 u.Id, u.DisplayName, AVG(p.Score) AS AvgScore
FROM dbo.Users u
JOIN dbo.Posts p ON u.Id = p.OwnerUserId
GROUP BY u.Id, u.DisplayName
ORDER BY AvgScore DESC;
GO

-- Optimizovano
SELECT TOP 20 UserId, DisplayName, AVG(Score) AS AvgScore
FROM dbo.PostDetails_MV
GROUP BY UserId, DisplayName
ORDER BY AvgScore DESC;
GO


-- Q5: Aktivnost po danima u sedmici
-- Neoptimizovano
SELECT DATENAME(WEEKDAY, p.CreationDate) AS DayOfWeek, COUNT(*) AS Posts
FROM dbo.Posts p
GROUP BY DATENAME(WEEKDAY, p.CreationDate)
ORDER BY Posts DESC;
GO

-- Optimizovano
SELECT DATENAME(WEEKDAY, CreationDate) AS DayOfWeek, COUNT(*) AS Posts
FROM dbo.PostDetails_MV
GROUP BY DATENAME(WEEKDAY, CreationDate)
ORDER BY Posts DESC;
GO



-- Q6: Postovi zadnja 3 mjeseca sa reputacijom > 5000
-- Neoptimizovan
SELECT p.Id, p.Title, u.DisplayName, u.Reputation, p.Score, p.CreationDate
FROM dbo.Posts p
JOIN dbo.Users u ON p.OwnerUserId = u.Id
WHERE p.CreationDate >= '2013-10-01'
  AND p.CreationDate < '2014-01-01'
  AND u.Reputation > 5000
ORDER BY p.Score DESC;
GO

-- Optimizovan
SELECT PostId, Title, DisplayName, Reputation, Score, CreationDate
FROM dbo.PostDetails_MV
WHERE CreationDate >= '2013-10-01'
  AND CreationDate < '2014-01-01'
  AND Reputation > 5000
ORDER BY Score DESC;
GO



-- Q7: Najposjećeniji postovi
-- Neopt
SELECT TOP 20 p.Id, p.Title, p.ViewCount
FROM dbo.Posts p
ORDER BY p.ViewCount DESC;
GO

-- Opt
SELECT TOP 20 PostId, Title, ViewCount
FROM dbo.PostDetails_MV
ORDER BY ViewCount DESC;
GO


-- Q8: Najaktivnije lokacije
-- Neopt
SELECT TOP 20 u.Location, COUNT(p.Id) AS PostCount
FROM dbo.Users u
JOIN dbo.Posts p ON u.Id = p.OwnerUserId
WHERE u.Location IS NOT NULL
GROUP BY u.Location
ORDER BY PostCount DESC;
GO

-- Opt
SELECT TOP 20 Location, COUNT(PostId) AS PostCount
FROM dbo.PostDetails_MV
WHERE Location IS NOT NULL
GROUP BY Location
ORDER BY PostCount DESC;
GO





-- Q9: Najaktivniji korisnici zadnjih 6 mjeseci
-- Neopt
-- Neoptimizovani
SELECT TOP 20 
       u.Id, 
       u.DisplayName,
       COUNT(DISTINCT p.Id) AS PostCount,
       COUNT(DISTINCT c.Id) AS CommentCount,
       COUNT(DISTINCT v.Id) AS VoteCount
FROM dbo.Users u
LEFT JOIN dbo.Posts p 
       ON u.Id = p.OwnerUserId 
      AND p.CreationDate >= '2013-07-01' 
      AND p.CreationDate < '2014-01-01'
LEFT JOIN dbo.Comments c 
       ON c.PostId = p.Id
LEFT JOIN dbo.Votes v 
       ON v.PostId = p.Id
GROUP BY u.Id, u.DisplayName
ORDER BY (COUNT(DISTINCT p.Id) + COUNT(DISTINCT c.Id) + COUNT(DISTINCT v.Id)) DESC;
GO


-- Optimizovani
SELECT TOP 20 
       UserId, 
       DisplayName,
       COUNT(PostId) AS PostCount,
       SUM(CommentTotal) AS CommentCount,
       SUM(VoteCount) AS VoteCount
FROM dbo.PostDetails_MV
WHERE CreationDate >= '2013-07-01' 
  AND CreationDate < '2014-01-01'
GROUP BY UserId, DisplayName
ORDER BY (COUNT(PostId) + SUM(CommentTotal) + SUM(VoteCount)) DESC;
GO



-- Q10: Najbolje rangirani korisnici prema Reputation Weighted Score
-- Neopt
SELECT TOP 20 u.Id, u.DisplayName,
       AVG(p.Score) * u.Reputation AS WeightedScore
FROM dbo.Users u
JOIN dbo.Posts p ON p.OwnerUserId = u.Id
GROUP BY u.Id, u.DisplayName, u.Reputation
ORDER BY WeightedScore DESC;
GO

-- Opt
SELECT TOP 20 UserId, DisplayName,
       AVG(Score) * MAX(Reputation) AS WeightedScore
FROM dbo.PostDetails_MV
GROUP BY UserId, DisplayName
ORDER BY WeightedScore DESC;
GO