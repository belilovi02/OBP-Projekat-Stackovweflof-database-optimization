USE StackOverflow2013;
GO

------------------------------------------------------------
-- Q1 — Komentari po korisnicima
------------------------------------------------------------
IF EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_Comments_UserId_CreationDate')
    DROP INDEX IX_Comments_UserId_CreationDate ON dbo.Comments;
GO

-- Neoptimizovani
DECLARE @TopN INT = 100, @Year INT = 2010, @MinRep INT = 1000;

SELECT TOP (@TopN) u.Id, u.DisplayName, COUNT(c.Id) AS CommentCount
FROM dbo.Users u
JOIN dbo.Comments c ON u.Id = c.UserId
WHERE YEAR(c.CreationDate) = @Year AND u.Reputation >= @MinRep
GROUP BY u.Id, u.DisplayName
ORDER BY CommentCount DESC;
GO

-- Dodaj index
CREATE INDEX IX_Comments_UserId_CreationDate ON dbo.Comments(UserId, CreationDate);
GO

-- Optimizovani
DECLARE @TopN INT = 100, @Year INT = 2010, @MinRep INT = 1000;
SELECT TOP (@TopN) u.Id, u.DisplayName, COUNT(c.Id) AS CommentCount
FROM dbo.Users u
JOIN dbo.Comments c WITH (INDEX(IX_Comments_UserId_CreationDate)) ON u.Id = c.UserId
WHERE c.CreationDate >= DATEFROMPARTS(@Year,1,1)
  AND c.CreationDate < DATEFROMPARTS(@Year+1,1,1)
  AND u.Reputation >= @MinRep
GROUP BY u.Id, u.DisplayName
ORDER BY CommentCount DESC;
GO


------------------------------------------------------------
-- Q2 — Najaktivniji korisnici po glasovima (Votes)
------------------------------------------------------------
-- Brisanje starog indeksa ako postoji
IF EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_Votes_PostId_VoteTypeId')
    DROP INDEX IX_Votes_PostId_VoteTypeId ON dbo.Votes;
GO

DECLARE @TopN INT = 200;
SELECT TOP (@TopN) u.Id, u.DisplayName, COUNT(v.Id) AS VoteCount
FROM dbo.Users u
JOIN dbo.Posts p ON p.OwnerUserId = u.Id
JOIN dbo.Votes v ON v.PostId = p.Id
WHERE v.VoteTypeId = 2   -- npr. upvotes
GROUP BY u.Id, u.DisplayName
ORDER BY VoteCount DESC;
GO


CREATE INDEX IX_Votes_PostId_VoteTypeId ON dbo.Votes(PostId, VoteTypeId);
GO

DECLARE @TopN INT = 200;
SELECT TOP (@TopN) u.Id, u.DisplayName, COUNT(v.Id) AS VoteCount
FROM dbo.Users u
JOIN dbo.Posts p WITH (INDEX(IX_Posts_OwnerUserId)) ON p.OwnerUserId = u.Id
JOIN dbo.Votes v WITH (INDEX(IX_Votes_PostId_VoteTypeId)) ON v.PostId = p.Id
WHERE v.VoteTypeId = 2
GROUP BY u.Id, u.DisplayName
ORDER BY VoteCount DESC;
GO



------------------------------------------------------------
-- Q3 — Najviše upvote-ovanih pitanja
------------------------------------------------------------
IF EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_Votes_VoteTypeId_PostId')
    DROP INDEX IX_Votes_VoteTypeId_PostId ON dbo.Votes;
GO

DECLARE @TopN INT = 100, @VoteTypeId INT = 2;

-- Neopt
SELECT TOP (@TopN) p.Id, p.Title, COUNT(*) AS Upvotes
FROM dbo.Posts p
JOIN dbo.Votes v ON v.PostId = p.Id
WHERE p.PostTypeId = 1 AND v.VoteTypeId = @VoteTypeId
GROUP BY p.Id, p.Title
ORDER BY Upvotes DESC;
GO

-- Index
CREATE INDEX IX_Votes_VoteTypeId_PostId ON dbo.Votes(VoteTypeId, PostId);
GO

-- Opt
DECLARE @TopN INT = 100, @VoteTypeId INT = 2;
SELECT TOP (@TopN) p.Id, p.Title, COUNT(*) AS Upvotes
FROM dbo.Posts p
JOIN dbo.Votes v WITH (INDEX(IX_Votes_VoteTypeId_PostId)) ON v.PostId = p.Id
WHERE p.PostTypeId = 1 AND v.VoteTypeId = @VoteTypeId
GROUP BY p.Id, p.Title
ORDER BY Upvotes DESC;
GO


------------------------------------------------------------
-- Q4 — Aktivni korisnici po odgovorima
------------------------------------------------------------
IF EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_Posts_OwnerUserId_PostTypeId_Score')
    DROP INDEX IX_Posts_OwnerUserId_PostTypeId_Score ON dbo.Posts;
GO

DECLARE @MinAns INT = 50, @MinScore INT = 5;

-- Neopt
SELECT u.Id, u.DisplayName, COUNT(p.Id) AS AnswerCount, AVG(p.Score) AS AvgScore
FROM dbo.Users u
JOIN dbo.Posts p ON p.OwnerUserId = u.Id
WHERE p.PostTypeId = 2
GROUP BY u.Id, u.DisplayName
HAVING COUNT(p.Id) >= @MinAns AND AVG(p.Score) > @MinScore
ORDER BY AnswerCount DESC;
GO

-- Index
CREATE INDEX IX_Posts_OwnerUserId_PostTypeId_Score ON dbo.Posts(OwnerUserId, PostTypeId, Score);
GO

-- Opt
DECLARE @MinAns INT = 50, @MinScore INT = 5;
SELECT u.Id, u.DisplayName, COUNT(p.Id) AS AnswerCount, AVG(p.Score) AS AvgScore
FROM dbo.Users u
JOIN dbo.Posts p WITH (INDEX(IX_Posts_OwnerUserId_PostTypeId_Score)) 
    ON p.OwnerUserId = u.Id AND p.PostTypeId = 2
GROUP BY u.Id, u.DisplayName
HAVING COUNT(p.Id) >= @MinAns AND AVG(p.Score) > @MinScore
ORDER BY AnswerCount DESC;
GO


------------------------------------------------------------
-- Q5 — Korisnici sa iznadprosječnim odgovorima
------------------------------------------------------------
IF EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_Posts_PostTypeId_Score')
    DROP INDEX IX_Posts_PostTypeId_Score ON dbo.Posts;
GO
IF EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_Posts_OwnerUserId_PostTypeId_Score')
Drop INDEX IX_Posts_OwnerUserId_PostTypeId_Score on dbo.Posts;

DECLARE @TopN INT = 30;

-- Neopt
SELECT TOP (@TopN)
    u.Id, u.DisplayName,
    COUNT(p.Id) AS AnswerCount,
    AVG(p.Score) AS AvgScore
FROM dbo.Users u
JOIN dbo.Posts p ON p.OwnerUserId = u.Id
WHERE p.PostTypeId = 2
GROUP BY u.Id, u.DisplayName
HAVING AVG(p.Score) > (SELECT AVG(Score) FROM dbo.Posts WHERE PostTypeId = 2)
ORDER BY AnswerCount DESC;
GO

-- Indexi
CREATE INDEX IX_Posts_OwnerUserId_PostTypeId_Score ON dbo.Posts(OwnerUserId, PostTypeId, Score);
CREATE INDEX IX_Posts_PostTypeId_Score ON dbo.Posts(PostTypeId, Score);
GO

-- Opt
DECLARE @TopN INT = 30;
SELECT TOP (@TopN)
    u.Id, u.DisplayName,
    COUNT(p.Id) AS AnswerCount,
    AVG(p.Score) AS AvgScore
FROM dbo.Users u
JOIN dbo.Posts p WITH (INDEX(IX_Posts_OwnerUserId_PostTypeId_Score))
    ON p.OwnerUserId = u.Id AND p.PostTypeId = 2
GROUP BY u.Id, u.DisplayName
HAVING AVG(p.Score) > (
    SELECT AVG(Score) FROM dbo.Posts WITH (INDEX(IX_Posts_PostTypeId_Score)) WHERE PostTypeId = 2
)
ORDER BY AnswerCount DESC;
GO

------------------------------------------------------------
-- Q6 — Korisnici s postovima u 2008, 2009 i 2010
------------------------------------------------------------
IF EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_Posts_OwnerUserId_CreationDate_PostTypeId')
    DROP INDEX IX_Posts_OwnerUserId_CreationDate_PostTypeId ON dbo.Posts;
GO

-- Neopt
SELECT u.Id, u.DisplayName
FROM dbo.Users u
WHERE EXISTS (
    SELECT 1 FROM dbo.Posts p
    WHERE p.OwnerUserId = u.Id AND p.PostTypeId = 1 AND YEAR(p.CreationDate) = 2008
)
AND EXISTS (
    SELECT 1 FROM dbo.Posts p
    WHERE p.OwnerUserId = u.Id AND p.PostTypeId = 1 AND YEAR(p.CreationDate) = 2009
)
AND EXISTS (
    SELECT 1 FROM dbo.Posts p
    WHERE p.OwnerUserId = u.Id AND p.PostTypeId = 1 AND YEAR(p.CreationDate) = 2010
);
GO

-- Index
CREATE INDEX IX_Posts_OwnerUserId_CreationDate_PostTypeId
    ON dbo.Posts (OwnerUserId, CreationDate, PostTypeId);
GO

-- Opt
SELECT u.Id, u.DisplayName
FROM dbo.Users u
WHERE EXISTS (
    SELECT 1 FROM dbo.Posts p WITH (INDEX(IX_Posts_OwnerUserId_CreationDate_PostTypeId))
    WHERE p.OwnerUserId = u.Id AND p.PostTypeId = 1 
      AND p.CreationDate >= '2008-01-01' AND p.CreationDate < '2009-01-01'
)
AND EXISTS (
    SELECT 1 FROM dbo.Posts p WITH (INDEX(IX_Posts_OwnerUserId_CreationDate_PostTypeId))
    WHERE p.OwnerUserId = u.Id AND p.PostTypeId = 1 
      AND p.CreationDate >= '2009-01-01' AND p.CreationDate < '2010-01-01'
)
AND EXISTS (
    SELECT 1 FROM dbo.Posts p WITH (INDEX(IX_Posts_OwnerUserId_CreationDate_PostTypeId))
    WHERE p.OwnerUserId = u.Id AND p.PostTypeId = 1 
      AND p.CreationDate >= '2010-01-01' AND p.CreationDate < '2011-01-01'
);
GO


------------------------------------------------------------
-- Q7 — Zadnji post korisnika sa reputacijom
------------------------------------------------------------
IF EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_Users_Reputation_Id')
    DROP INDEX IX_Users_Reputation_Id ON dbo.Users;
IF EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_Posts_OwnerUserId_CreationDate')
    DROP INDEX IX_Posts_OwnerUserId_CreationDate ON dbo.Posts;
GO

DECLARE @TopN INT = 200, @MinRep INT = 1000;

-- Neopt
SELECT TOP (@TopN) u.Id, u.DisplayName, MAX(p.CreationDate) AS LastPost
FROM dbo.Users u
JOIN dbo.Posts p ON p.OwnerUserId = u.Id
WHERE u.Reputation >= @MinRep
GROUP BY u.Id, u.DisplayName
ORDER BY LastPost DESC;
GO

-- Indexi
CREATE INDEX IX_Users_Reputation_Id ON dbo.Users (Reputation, Id);
CREATE INDEX IX_Posts_OwnerUserId_CreationDate ON dbo.Posts (OwnerUserId, CreationDate);
GO

-- Opt
DECLARE @TopN INT = 200, @MinRep INT = 1000;
SELECT TOP (@TopN) u.Id, u.DisplayName, MAX(p.CreationDate) AS LastPost
FROM dbo.Users u
JOIN dbo.Posts p ON p.OwnerUserId = u.Id
WHERE u.Reputation >= @MinRep
GROUP BY u.Id, u.DisplayName
ORDER BY LastPost DESC;
GO