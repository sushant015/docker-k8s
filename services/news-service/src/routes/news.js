const express = require("express");
const router = express.Router();
const { news } = require("../data/mockNews");

/**
 * GET /api/news
 * Returns all news articles with optional ?category and ?limit filters.
 */
router.get("/", (req, res) => {
  let result = [...news];
  const { category, limit, tag } = req.query;

  if (category) {
    result = result.filter(
      (n) => n.category.toLowerCase() === category.toLowerCase()
    );
  }

  if (tag) {
    result = result.filter((n) =>
      n.tags.some((t) => t.toLowerCase() === tag.toLowerCase())
    );
  }

  if (limit) {
    const count = parseInt(limit, 10);
    if (!isNaN(count) && count > 0) {
      result = result.slice(0, count);
    }
  }

  res.json({
    success: true,
    total: result.length,
    data: result,
  });
});

/**
 * GET /api/news/:id
 * Returns a single news article by ID.
 */
router.get("/:id", (req, res) => {
  const article = news.find((n) => n.id === req.params.id);

  if (!article) {
    return res.status(404).json({
      success: false,
      message: `Article with id '${req.params.id}' not found`,
    });
  }

  res.json({ success: true, data: article });
});

/**
 * GET /api/news/categories/all
 * Returns the distinct list of categories.
 */
router.get("/categories/all", (req, res) => {
  const categories = [...new Set(news.map((n) => n.category))];
  res.json({ success: true, data: categories });
});

module.exports = router;
