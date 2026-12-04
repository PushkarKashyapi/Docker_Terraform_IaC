require("dotenv").config();

const express = require("express");
const mongoose = require("mongoose");

const connectDB = require("./config/db");
const userRoutes = require("./routes/userRoutes");
const encryptionRoutes = require("./routes/encryptionRoutes");

const app = express();

app.use(express.json({ limit: "64kb" }));

// Health check
app.get("/health", (req, res) => {
  res.status(200).json({ status: "healthy" });
});

// Readiness check
app.get("/ready", (req, res) => {
  if (mongoose.connection.readyState === 1) {
    return res.status(200).json({
      status: "ready",
      database: "connected"
    });
  }

  return res.status(503).json({
    status: "not ready",
    database: "disconnected"
  });
});

// Root
app.get("/", (req, res) => {
  res.json({
    message: "Secure Vault API is running!"
  });
});

// Application routes
app.use("/api/users", userRoutes);
app.use("/api", encryptionRoutes);

const PORT = process.env.PORT || 3000;

const startServer = async () => {
  try {
    await connectDB();

    app.listen(PORT, "0.0.0.0", () => {
      console.log(`Server running on port ${PORT}`);
    });
  } catch (error) {
    console.error("Application startup failed:", error);
    process.exit(1);
  }
};

startServer();