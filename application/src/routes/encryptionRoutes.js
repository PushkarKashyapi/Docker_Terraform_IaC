
const express = require("express");

const router = express.Router();

const {
    encryptText,
    decryptText
} = require("../controllers/encryptionController");

// Encrypt API
router.post("/encrypt", encryptText);

// Decrypt API
router.post("/decrypt", decryptText);

module.exports = router;
