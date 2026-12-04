
const crypto = require("crypto");
const { promisify } = require("util");

const scrypt = promisify(crypto.scrypt);

const config = require("../config/encryption");

// ENCRYPT TEXT
const encryptText = async (req, res) => {
    try {
        const { text, password } = req.body;

        // Validate input
        if (
            typeof text !== "string" ||
            text.length === 0 ||
            Buffer.byteLength(text, "utf8") > 40000 ||
            typeof password !== "string" ||
            password.length < 12 ||
            password.length > 128
        ) {
            return res.status(400).json({
                success: false,
                message: "Valid text and a 12-128 character password are required"
            });
        }

        // Generate random salt and IV
        const salt = crypto.randomBytes(config.SALT_LENGTH);
        const iv = crypto.randomBytes(config.IV_LENGTH);

        // Derive 256-bit encryption key
        const key = await scrypt(
            password,
            salt,
            config.KEY_LENGTH,
            config.SCRYPT
        );

        // Create AES encryption cipher
        const cipher = crypto.createCipheriv(
            config.ALGORITHM,
            key,
            iv
        );

        // Encrypt original text
        const encrypted = Buffer.concat([
            cipher.update(text, "utf8"),
            cipher.final()
        ]);

        // Get authentication tag
        const authTag = cipher.getAuthTag();

        // Convert encrypted data into Base64
        const encryptedData = encrypted.toString("base64");

        // Split encrypted data into four parts
        const chunkSize = Math.ceil(
            encryptedData.length / config.PARTS
        );

        const parts = Array.from(
            { length: config.PARTS },
            (_, index) =>
                encryptedData.slice(
                    index * chunkSize,
                    (index + 1) * chunkSize
                )
        );

        return res.status(200).json({
            success: true,
            algorithm: config.ALGORITHM,

            parts,

            metadata: {
                salt: salt.toString("base64"),
                iv: iv.toString("base64"),
                authTag: authTag.toString("base64")
            }
        });

    } catch (error) {
        console.error("Encryption operation failed");

        return res.status(500).json({
            success: false,
            message: "Encryption failed"
        });
    }
};


// DECRYPT TEXT
const decryptText = async (req, res) => {
    try {
        const { parts, password, metadata } = req.body;

        // Validate request
        if (
            !Array.isArray(parts) ||
            parts.length !== config.PARTS ||
            !parts.every(part => typeof part === "string") ||
            typeof password !== "string" ||
            password.length < 12 ||
            password.length > 128 ||
            !metadata ||
            typeof metadata.salt !== "string" ||
            typeof metadata.iv !== "string" ||
            typeof metadata.authTag !== "string"
        ) {
            return res.status(400).json({
                success: false,
                message: "Invalid encryption data"
            });
        }

        // Decode metadata
        const salt = Buffer.from(metadata.salt, "base64");
        const iv = Buffer.from(metadata.iv, "base64");
        const authTag = Buffer.from(metadata.authTag, "base64");

        // Validate metadata lengths and encoding
        if (
            salt.length !== config.SALT_LENGTH ||
            iv.length !== config.IV_LENGTH ||
            authTag.length !== config.AUTH_TAG_LENGTH ||
            salt.toString("base64") !== metadata.salt ||
            iv.toString("base64") !== metadata.iv ||
            authTag.toString("base64") !== metadata.authTag
        ) {
            return res.status(400).json({
                success: false,
                message: "Invalid encryption metadata"
            });
        }

        // Join all four encrypted parts
        const encryptedData = parts.join("");

        if (
            encryptedData.length === 0 ||
            encryptedData.length > 55000 ||
            !/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(encryptedData)
        ) {
            return res.status(400).json({
                success: false,
                message: "Invalid encrypted parts"
            });
        }

        const encryptedBuffer = Buffer.from(
            encryptedData,
            "base64"
        );

        // Derive the same encryption key
        const key = await scrypt(
            password,
            salt,
            config.KEY_LENGTH,
            config.SCRYPT
        );

        // Create AES decryption cipher
        const decipher = crypto.createDecipheriv(
            config.ALGORITHM,
            key,
            iv
        );

        // Verify authentication tag
        decipher.setAuthTag(authTag);

        // Decrypt data
        const decrypted = Buffer.concat([
            decipher.update(encryptedBuffer),
            decipher.final()
        ]);

        return res.status(200).json({
            success: true,
            decryptedText: decrypted.toString("utf8")
        });

    } catch (error) {
        return res.status(400).json({
            success: false,
            message: "Decryption failed: incorrect password or corrupted data"
        });
    }
};


module.exports = {
    encryptText,
    decryptText
};
