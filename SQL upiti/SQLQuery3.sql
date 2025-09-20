/* ======================
   H3: Stored procedure testiranje
   ====================== */

-- Q1: Top korisnici po engagementu
CREATE OR ALTER PROCEDURE dbo.sp_H3_Q1
  @TopN INT = 20
AS
BEGIN
  SET NOCOUNT ON;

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

END
GO

-- Q2: Najviše komentirani postovi
CREATE OR ALTER PROCEDURE dbo.sp_H3_Q2
  @TopN INT = 20
AS
BEGIN
  SET NOCOUNT ON;

  SELECT TOP (@TopN) p.Id, p.Title, COUNT(c.Id) AS CommentCount
  FROM dbo.Posts p
  JOIN dbo.Comments c ON c.PostId = p.Id
  GROUP BY p.Id, p.Title
  ORDER BY CommentCount DESC;
END
GO

-- Q3: Ukupni glasovi po korisniku
CREATE OR ALTER PROCEDURE dbo.sp_H3_Q3
  @TopN INT = 20
AS
BEGIN
  SET NOCOUNT ON;

  SELECT TOP (@TopN) u.Id, u.DisplayName, COUNT(v.Id) AS TotalVotes
  FROM dbo.Users u
  JOIN dbo.Posts p ON u.Id = p.OwnerUserId
  JOIN dbo.Votes v ON v.PostId = p.Id
  GROUP BY u.Id, u.DisplayName
  ORDER BY TotalVotes DESC;
END
GO

/* ======================
   DML procedure
   ====================== */

-- Insert komentar
CREATE OR ALTER PROCEDURE dbo.sp_H3_InsertComment
  @PostId INT, @UserId INT, @Text NVARCHAR(MAX)
AS
BEGIN
  SET NOCOUNT ON;

  INSERT INTO dbo.Comments (PostId, UserId, Text, CreationDate)
  OUTPUT INSERTED.Id, INSERTED.PostId, INSERTED.UserId
  VALUES (@PostId, @UserId, @Text, GETDATE());
END
GO

-- Update reputacije korisnika
CREATE OR ALTER PROCEDURE dbo.sp_H3_UpdateReputation
  @UserId INT, @Delta INT
AS
BEGIN
  UPDATE dbo.Users
  SET Reputation = Reputation + @Delta
  WHERE Id = @UserId;
END
GO

-- Delete komentara
CREATE OR ALTER PROCEDURE dbo.sp_H3_DeleteComment
  @CommentId INT
AS
BEGIN
  DELETE FROM dbo.Comments WHERE Id = @CommentId;
END
GO


