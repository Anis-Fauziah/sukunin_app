const express = require('express');
const mysql = require('mysql2');
const cors = require('cors');
const bodyParser = require('body-parser');
const WebSocket = require('ws');
const { sendNotification } = require('./fcm_helper');

const app = express();
const PORT = process.env.PORT || 8081; // Fallback to 8081 to avoid conflict on 8080

// Middleware
app.use(cors());
app.use(bodyParser.json({ limit: '50mb' }));
app.use(bodyParser.urlencoded({ limit: '50mb', extended: true }));

// MySQL Connection Pool
const db = mysql.createPool({
    host: process.env.DB_HOST || 'localhost',
    user: process.env.DB_USER || 'root',
    password: process.env.DB_PASSWORD || '',
    database: process.env.DB_NAME || 'sukunin_db',
    waitForConnections: true,
    connectionLimit: 10,
    queueLimit: 0
});

// Test Database Connection and Auto-run Migrations on Startup
db.getConnection((err, connection) => {
    if (err) {
        console.error('[STARTUP] Database Connection: FAILED -', err.message);
    } else {
        console.log('[STARTUP] Database Connection: SUCCESS - Connected successfully to sukunin_db');
        
        // Auto-run schema initialization
        const createAddressesTable = `
            CREATE TABLE IF NOT EXISTS addresses (
                id INT PRIMARY KEY AUTO_INCREMENT,
                user_id INT NOT NULL,
                label VARCHAR(50) NOT NULL,
                receiver_name VARCHAR(100) NOT NULL,
                phone_number VARCHAR(20) NOT NULL,
                address_line TEXT NOT NULL,
                city VARCHAR(100) NOT NULL,
                district VARCHAR(100) NOT NULL,
                postal_code VARCHAR(10) NOT NULL,
                is_default TINYINT(1) DEFAULT 0,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
            )
        `;
        connection.query(createAddressesTable, (err) => {
            if (err) {
                console.error('[MIGRATION] Failed to create addresses table:', err.message);
            } else {
                console.log('[MIGRATION] Table addresses is ready');
                
                // Check if orders table has address_id column
                const checkAddressIdColumn = "SHOW COLUMNS FROM orders LIKE 'address_id'";
                connection.query(checkAddressIdColumn, (err, cols) => {
                    if (!err && cols.length === 0) {
                        const addAddressIdColumn = `
                            ALTER TABLE orders 
                            ADD COLUMN address_id INT NULL,
                            ADD FOREIGN KEY (address_id) REFERENCES addresses(id) ON DELETE SET NULL
                        `;
                        connection.query(addAddressIdColumn, (err) => {
                            if (err) {
                                console.error('[MIGRATION] Failed to add address_id to orders table:', err.message);
                            } else {
                                console.log('[MIGRATION] Added address_id column to orders table successfully');
                            }
                        });
                    }
                });
            }
        });

        const createNotificationsTable = `
            CREATE TABLE IF NOT EXISTS notifications (
                id INT PRIMARY KEY AUTO_INCREMENT,
                buyer_id INT NULL,
                seller_id INT NOT NULL,
                title VARCHAR(255) NOT NULL,
                body TEXT NOT NULL,
                type VARCHAR(50) DEFAULT 'promo',
                is_read BOOLEAN DEFAULT FALSE,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY (seller_id) REFERENCES users(id) ON DELETE CASCADE,
                FOREIGN KEY (buyer_id) REFERENCES users(id) ON DELETE CASCADE
            )
        `;
        connection.query(createNotificationsTable, (err) => {
            if (err) {
                console.error('[MIGRATION] Failed to create notifications table:', err.message);
            } else {
                console.log('[MIGRATION] Table notifications is ready');
                
                // Add is_read column to notifications if not exists
                connection.query("SHOW COLUMNS FROM notifications LIKE 'is_read'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE notifications ADD COLUMN is_read BOOLEAN DEFAULT FALSE", (err) => {
                            if (err) console.error('[MIGRATION] Failed to add is_read column to notifications:', err.message);
                            else console.log('[MIGRATION] Added is_read column to notifications');
                        });
                    }
                });
            }
        });

        // Create product_variants table
        const createVariantsTable = `
            CREATE TABLE IF NOT EXISTS product_variants (
                id INT PRIMARY KEY AUTO_INCREMENT,
                product_id INT NOT NULL,
                size_name VARCHAR(50) NOT NULL,
                weight_gram INT,
                price INT NOT NULL,
                stock INT NOT NULL DEFAULT 0,
                sku VARCHAR(100) UNIQUE,
                is_available BOOLEAN DEFAULT TRUE,
                FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
            )
        `;
        connection.query(createVariantsTable, (err) => {
            if (err) {
                console.error('[MIGRATION] Failed to create product_variants table:', err.message);
            } else {
                console.log('[MIGRATION] Table product_variants is ready');

                // Check products table for old columns and drop them, add new columns
                connection.query("SHOW COLUMNS FROM products LIKE 'price'", (err, cols) => {
                    if (!err && cols.length > 0) {
                        connection.query("ALTER TABLE products DROP COLUMN price", (err) => {
                            if (!err) console.log('[MIGRATION] Dropped price column from products');
                        });
                    }
                });

                connection.query("SHOW COLUMNS FROM products LIKE 'stock'", (err, cols) => {
                    if (!err && cols.length > 0) {
                        connection.query("ALTER TABLE products DROP COLUMN stock", (err) => {
                            if (!err) console.log('[MIGRATION] Dropped stock column from products');
                        });
                    }
                });

                connection.query("SHOW COLUMNS FROM products LIKE 'variant'", (err, cols) => {
                    if (!err && cols.length > 0) {
                        connection.query("ALTER TABLE products DROP COLUMN variant", (err) => {
                            if (!err) console.log('[MIGRATION] Dropped variant column from products');
                        });
                    }
                });

                connection.query("SHOW COLUMNS FROM products LIKE 'category'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE products ADD COLUMN category VARCHAR(50) DEFAULT 'sukun'", (err) => {
                            if (!err) console.log('[MIGRATION] Added category column to products');
                        });
                    }
                });

                connection.query("SHOW COLUMNS FROM products LIKE 'is_active'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE products ADD COLUMN is_active BOOLEAN DEFAULT TRUE", (err) => {
                            if (!err) console.log('[MIGRATION] Added is_active column to products');
                        });
                    }
                });

                // Check orders table for variant_id, variant_size, and price
                connection.query("SHOW COLUMNS FROM orders LIKE 'variant_id'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE orders ADD COLUMN variant_id INT NULL, ADD FOREIGN KEY (variant_id) REFERENCES product_variants(id) ON DELETE SET NULL", (err) => {
                            if (!err) console.log('[MIGRATION] Added variant_id column to orders');
                        });
                    }
                });

                connection.query("SHOW COLUMNS FROM orders LIKE 'variant_size'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE orders ADD COLUMN variant_size VARCHAR(50) NULL", (err) => {
                            if (!err) console.log('[MIGRATION] Added variant_size column to orders');
                        });
                    }
                });

                connection.query("SHOW COLUMNS FROM orders LIKE 'price'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE orders ADD COLUMN price INT NULL", (err) => {
                            if (!err) console.log('[MIGRATION] Added price column to orders');
                        });
                    }
                });

                connection.query("SHOW COLUMNS FROM orders LIKE 'transaction_id'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE orders ADD COLUMN transaction_id VARCHAR(50) NULL", (err) => {
                            if (!err) console.log('[MIGRATION] Added transaction_id column to orders');
                        });
                    }
                });

                // Check users table for phone, full_name, and avatar_url
                connection.query("SHOW COLUMNS FROM users LIKE 'phone'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE users ADD COLUMN phone VARCHAR(20) DEFAULT NULL", (err) => {
                            if (!err) console.log('[MIGRATION] Added phone column to users');
                        });
                    }
                });
                connection.query("SHOW COLUMNS FROM users LIKE 'full_name'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE users ADD COLUMN full_name VARCHAR(100) DEFAULT NULL", (err) => {
                            if (!err) console.log('[MIGRATION] Added full_name column to users');
                        });
                    }
                });
                connection.query("SHOW COLUMNS FROM users LIKE 'avatar_url'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE users ADD COLUMN avatar_url VARCHAR(255) DEFAULT NULL", (err) => {
                            if (!err) console.log('[MIGRATION] Added avatar_url column to users');
                        });
                    }
                });

                // Check addresses table for notes
                connection.query("SHOW COLUMNS FROM addresses LIKE 'notes'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE addresses ADD COLUMN notes VARCHAR(255) DEFAULT NULL", (err) => {
                            if (!err) console.log('[MIGRATION] Added notes column to addresses');
                        });
                    }
                });

                // Check orders table for new checkout columns
                connection.query("SHOW COLUMNS FROM orders LIKE 'notes'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE orders ADD COLUMN notes TEXT DEFAULT NULL", (err) => {
                            if (!err) console.log('[MIGRATION] Added notes column to orders');
                        });
                    }
                });
                connection.query("SHOW COLUMNS FROM orders LIKE 'payment_method'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE orders ADD COLUMN payment_method VARCHAR(50) DEFAULT NULL", (err) => {
                            if (!err) console.log('[MIGRATION] Added payment_method column to orders');
                        });
                    }
                });
                connection.query("SHOW COLUMNS FROM orders LIKE 'delivery_fee'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE orders ADD COLUMN delivery_fee INT DEFAULT 0", (err) => {
                            if (!err) console.log('[MIGRATION] Added delivery_fee column to orders');
                        });
                    }
                });
                connection.query("SHOW COLUMNS FROM orders LIKE 'total_amount'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE orders ADD COLUMN total_amount INT DEFAULT 0", (err) => {
                            if (!err) console.log('[MIGRATION] Added total_amount column to orders');
                        });
                    }
                });
                connection.query("SHOW COLUMNS FROM orders LIKE 'grand_total'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE orders ADD COLUMN grand_total INT DEFAULT 0", (err) => {
                            if (!err) console.log('[MIGRATION] Added grand_total column to orders');
                        });
                    }
                });

                // Modify image_url and avatar_url columns to LONGTEXT to support base64 images
                connection.query("ALTER TABLE products MODIFY COLUMN image_url LONGTEXT", (err) => {
                    if (err) console.error('[MIGRATION] Failed to modify products.image_url:', err.message);
                    else console.log('[MIGRATION] Modified products.image_url column to LONGTEXT');
                });
                connection.query("ALTER TABLE users MODIFY COLUMN avatar_url LONGTEXT", (err) => {
                    if (err) console.error('[MIGRATION] Failed to modify users.avatar_url:', err.message);
                    else console.log('[MIGRATION] Modified users.avatar_url column to LONGTEXT');
                });

                // Add is_deleted column to products if not exists
                connection.query("SHOW COLUMNS FROM products LIKE 'is_deleted'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE products ADD COLUMN is_deleted BOOLEAN DEFAULT FALSE", (err) => {
                            if (err) console.error('[MIGRATION] Failed to add is_deleted column to products:', err.message);
                            else console.log('[MIGRATION] Added is_deleted column to products');
                        });
                    }
                });

                // Add is_deleted column to product_variants if not exists
                connection.query("SHOW COLUMNS FROM product_variants LIKE 'is_deleted'", (err, cols) => {
                    if (!err && cols.length === 0) {
                        connection.query("ALTER TABLE product_variants ADD COLUMN is_deleted BOOLEAN DEFAULT FALSE", (err) => {
                            if (err) console.error('[MIGRATION] Failed to add is_deleted column to product_variants:', err.message);
                            else console.log('[MIGRATION] Added is_deleted column to product_variants');
                        });
                    }
                });
            }
        });
        
        connection.release();
    }
});

// Define WebSocket server globally so it can be initialized after HTTP server starts
let wss;

// Broadcast order to all connected clients
const broadcastNewOrder = (order) => {
    if (wss) {
        wss.clients.forEach((client) => {
            if (client.readyState === WebSocket.OPEN) {
                client.send(JSON.stringify({
                    event: 'NEW_ORDER',
                    order: order
                }));
            }
        });
    }
};

// Token Helper functions for Authentication
const generateToken = (user) => {
    // Generate a simple token based on base64 encoding (userId:role:timestamp)
    const payload = `${user.id}:${user.role}:${Date.now()}`;
    return Buffer.from(payload).toString('base64');
};

// Middleware: verifyToken for protected routes
const verifyToken = (req, res, next) => {
    const authHeader = req.headers['authorization'];
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
        return res.status(401).json({ message: 'Access Denied: No token provided' });
    }
    const token = authHeader.split(' ')[1];
    try {
        const decoded = Buffer.from(token, 'base64').toString('utf-8');
        const [id, role, timestamp] = decoded.split(':');
        if (!id || !role || !timestamp) {
            return res.status(401).json({ message: 'Invalid token format' });
        }
        req.user = { id: parseInt(id), role };
        next();
    } catch (err) {
        return res.status(400).json({ message: 'Invalid token' });
    }
};

// --- AUTH ENDPOINTS ---

const validatePassword = (password) => {
    if (!password || password.length < 8) {
        return 'Password minimal 8 karakter';
    }
    if (!/[A-Z]/.test(password)) {
        return 'Password harus mengandung minimal satu huruf kapital (A-Z)';
    }
    if (!/[a-z]/.test(password)) {
        return 'Password harus mengandung minimal satu huruf kecil (a-z)';
    }
    if (!/[0-9]/.test(password)) {
        return 'Password harus mengandung minimal satu angka (0-9)';
    }
    if (!/[!@#\$&*~._\-]/.test(password)) {
        return 'Password harus mengandung minimal satu karakter spesial (!@#$&*~._-)';
    }
    return null;
};

// 1. Endpoint Register (POST /api/register)
app.post('/api/register', (req, res) => {
    const { name, email, password, role, phone, full_name } = req.body;

    const resolvedFullName = full_name || name;
    const resolvedName = name || resolvedFullName;

    if (!resolvedFullName || !email || !password || !phone) {
        return res.status(400).json({ message: 'Nama lengkap, email, password, dan nomor HP wajib diisi' });
    }

    // Validate password strength
    const passwordError = validatePassword(password);
    if (passwordError) {
        return res.status(400).json({ message: passwordError });
    }

    // Validate phone number: minimal 10 digit, numeric only
    if (phone.length < 10) {
        return res.status(400).json({ message: 'Nomor HP minimal 10 digit' });
    }
    if (!/^\d+$/.test(phone)) {
        return res.status(400).json({ message: 'Nomor HP hanya boleh berisi angka' });
    }

    const userRole = role || 'buyer';
    if (userRole !== 'buyer' && userRole !== 'seller') {
        return res.status(400).json({ message: 'Role tidak valid. Harus buyer atau seller' });
    }

    const query = 'INSERT INTO users (name, email, password, role, phone, full_name) VALUES (?, ?, ?, ?, ?, ?)';
    db.query(query, [resolvedName, email, password, userRole, phone, resolvedFullName], (err, results) => {
        if (err) {
            if (err.code === 'ER_DUP_ENTRY') {
                return res.status(400).json({ message: 'Email sudah terdaftar' });
            }
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        res.status(201).json({
            message: 'User registered successfully',
            userId: results.insertId
        });
    });
});

// 2. Endpoint Login (POST /api/login)
app.post('/api/login', (req, res) => {
    const { email, password } = req.body;

    if (!email || !password) {
        return res.status(400).json({ message: 'Email and password are required' });
    }

    const query = 'SELECT id, name, email, password, role, phone, full_name, avatar_url, fcm_token, created_at FROM users WHERE email = ?';
    db.query(query, [email], (err, results) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (results.length === 0) {
            return res.status(401).json({ message: 'Invalid email or password' });
        }

        const user = results[0];
        // Plain password check
        if (user.password !== password) {
            return res.status(401).json({ message: 'Invalid email or password' });
        }

        const token = generateToken(user);
        res.status(200).json({
            message: 'Login successful',
            token: token,
            user: {
                id: user.id,
                name: user.name,
                email: user.email,
                role: user.role,
                phone: user.phone,
                full_name: user.full_name,
                avatar_url: user.avatar_url,
                fcm_token: user.fcm_token,
                created_at: user.created_at
            }
        });
    });
});

// 2.1. Endpoint Login Google (POST /api/login-google)
app.post('/api/login-google', (req, res) => {
    const { email, name, role } = req.body;

    if (!email) {
        return res.status(400).json({ message: 'Email wajib diisi' });
    }

    // Check if user already exists
    const checkQuery = 'SELECT id, name, email, password, role, phone, full_name, avatar_url, fcm_token, created_at FROM users WHERE email = ?';
    db.query(checkQuery, [email], (err, results) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }

        if (results.length > 0) {
            // User exists, log them in directly (bypass password check since verified via Google/Firebase)
            const user = results[0];
            const token = generateToken(user);
            return res.status(200).json({
                message: 'Login successful',
                token: token,
                user: {
                    id: user.id,
                    name: user.name,
                    email: user.email,
                    role: user.role,
                    phone: user.phone,
                    full_name: user.full_name,
                    avatar_url: user.avatar_url,
                    fcm_token: user.fcm_token,
                    created_at: user.created_at
                }
            });
        } else {
            // User does not exist, automatically register them
            const userRole = role || 'buyer';
            const resolvedName = name || 'Google User';
            const resolvedFullName = resolvedName;
            // Generate a random strong dummy password
            const dummyPassword = Math.random().toString(36).slice(-10) + 'A1!';
            const phone = '080000000000'; // Default phone for social logins

            const insertQuery = 'INSERT INTO users (name, email, password, role, phone, full_name) VALUES (?, ?, ?, ?, ?, ?)';
            db.query(insertQuery, [resolvedName, email, dummyPassword, userRole, phone, resolvedFullName], (err, insertResults) => {
                if (err) {
                    return res.status(500).json({ message: 'Database error during automatic registration', error: err.message });
                }

                // Fetch the newly created user
                db.query(checkQuery, [email], (err, fetchResults) => {
                    if (err || fetchResults.length === 0) {
                        return res.status(500).json({ message: 'Failed to retrieve registered user profile' });
                    }
                    const user = fetchResults[0];
                    const token = generateToken(user);
                    res.status(200).json({
                        message: 'Login successful',
                        token: token,
                        user: {
                            id: user.id,
                            name: user.name,
                            email: user.email,
                            role: user.role,
                            phone: user.phone,
                            full_name: user.full_name,
                            avatar_url: user.avatar_url,
                            fcm_token: user.fcm_token,
                            created_at: user.created_at
                        }
                    });
                });
            });
        }
    });
});

// 3. Endpoint Update FCM Token (PUT /api/users/fcm)
app.put('/api/users/fcm', verifyToken, (req, res) => {
    const { fcm_token } = req.body;
    const query = 'UPDATE users SET fcm_token = ? WHERE id = ?';
    db.query(query, [fcm_token || null, req.user.id], (err) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        res.status(200).json({ message: 'FCM token updated successfully' });
    });
});

// 3.1. Endpoint Update Profile (PUT /api/users/profile)
app.put('/api/users/profile', verifyToken, (req, res) => {
    const { full_name, phone, avatar_url } = req.body;
    const userId = req.user.id;

    if (!full_name || !phone) {
        return res.status(400).json({ message: 'Nama lengkap dan nomor HP wajib diisi' });
    }

    if (phone.length < 10) {
        return res.status(400).json({ message: 'Nomor HP minimal 10 digit' });
    }
    if (!/^\d+$/.test(phone)) {
        return res.status(400).json({ message: 'Nomor HP hanya boleh berisi angka' });
    }

    // We update name too for backwards compatibility with parts of UI using user.name
    const query = 'UPDATE users SET name = ?, full_name = ?, phone = ?, avatar_url = ? WHERE id = ?';
    db.query(query, [full_name, full_name, phone, avatar_url || null, userId], (err) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }

        // Fetch updated user
        db.query('SELECT id, name, email, role, phone, full_name, avatar_url, fcm_token, created_at FROM users WHERE id = ?', [userId], (err, results) => {
            if (err || results.length === 0) {
                return res.status(200).json({ message: 'Profile updated successfully' });
            }
            res.status(200).json({
                message: 'Profile updated successfully',
                user: results[0]
            });
        });
    });
});

// 3.2. Endpoint Change Password (PUT /api/users/change-password)
app.put('/api/users/change-password', verifyToken, (req, res) => {
    const { old_password, new_password } = req.body;
    const userId = req.user.id;

    if (!old_password || !new_password) {
        return res.status(400).json({ message: 'Password lama dan password baru wajib diisi' });
    }

    // Validate password strength
    const passwordError = validatePassword(new_password);
    if (passwordError) {
        return res.status(400).json({ message: passwordError });
    }

    db.query('SELECT password FROM users WHERE id = ?', [userId], (err, results) => {
        if (err || results.length === 0) {
            return res.status(500).json({ message: 'Database error' });
        }
        if (results[0].password !== old_password) {
            return res.status(400).json({ message: 'Password lama salah' });
        }

        db.query('UPDATE users SET password = ? WHERE id = ?', [new_password, userId], (err) => {
            if (err) {
                return res.status(500).json({ message: 'Database error' });
            }
            res.status(200).json({ message: 'Password berhasil diubah' });
        });
    });
});

// --- PRODUCT CRUD ENDPOINTS ---

// 3. GET /api/products -> Get all products with nested variants
app.get('/api/products', (req, res) => {
    const query = `
        SELECT p.*, u.name AS seller_name,
               COALESCE((SELECT SUM(o.quantity) FROM orders o WHERE o.product_id = p.id), 0) AS sold
        FROM products p 
        JOIN users u ON p.seller_id = u.id
        WHERE p.is_deleted = 0
    `;
    db.query(query, (err, products) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (products.length === 0) {
            return res.status(200).json([]);
        }
        
        const productIds = products.map(p => p.id);
        const variantQuery = 'SELECT * FROM product_variants WHERE product_id IN (?) AND is_deleted = 0';
        db.query(variantQuery, [productIds], (err, variants) => {
            if (err) {
                return res.status(500).json({ message: 'Database error fetching variants', error: err.message });
            }
            
            // Map variants to products
            const productMap = {};
            products.forEach(p => {
                p.variants = [];
                productMap[p.id] = p;
            });
            
            variants.forEach(v => {
                if (productMap[v.product_id]) {
                    productMap[v.product_id].variants.push(v);
                }
            });
            
            res.status(200).json(products);
        });
    });
});

// 3.1. GET /api/products/:id -> Get single product with nested variants
app.get('/api/products/:id', (req, res) => {
    const productId = req.params.id;
    const query = `
        SELECT p.*, u.name AS seller_name,
               COALESCE((SELECT SUM(o.quantity) FROM orders o WHERE o.product_id = p.id), 0) AS sold
        FROM products p 
        JOIN users u ON p.seller_id = u.id
        WHERE p.id = ? AND p.is_deleted = 0
    `;
    db.query(query, [productId], (err, results) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (results.length === 0) {
            return res.status(404).json({ message: 'Product not found' });
        }
        
        const product = results[0];
        const variantQuery = 'SELECT * FROM product_variants WHERE product_id = ? AND is_deleted = 0';
        db.query(variantQuery, [productId], (err, variants) => {
            if (err) {
                return res.status(500).json({ message: 'Database error fetching variants', error: err.message });
            }
            product.variants = variants;
            res.status(200).json(product);
        });
    });
});

// 4. POST /api/products -> Create a product (Seller Only)
app.post('/api/products', verifyToken, (req, res) => {
    if (req.user.role !== 'seller') {
        return res.status(403).json({ message: 'Forbidden: Only sellers can create products' });
    }

    const { name, description, image_url, category, is_active, variants } = req.body;
    if (!name) {
        return res.status(400).json({ message: 'Product name is required' });
    }

    const productCategory = category || 'sukun';
    const productIsActive = is_active !== undefined ? is_active : true;

    const query = `
        INSERT INTO products (seller_id, name, description, image_url, category, is_active) 
        VALUES (?, ?, ?, ?, ?, ?)
    `;
    const values = [req.user.id, name, description || null, image_url || null, productCategory, productIsActive];

    db.query(query, values, (err, results) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        const productId = results.insertId;

        // If variants are provided, insert them
        if (variants && Array.isArray(variants) && variants.length > 0) {
            const variantValues = variants.map(v => [
                productId,
                v.size_name,
                v.weight_gram || null,
                parseInt(v.price),
                parseInt(v.stock) || 0,
                v.sku || null,
                v.is_available !== undefined ? v.is_available : true
            ]);

            const insertVariantsQuery = `
                INSERT INTO product_variants (product_id, size_name, weight_gram, price, stock, sku, is_available)
                VALUES ?
            `;
            db.query(insertVariantsQuery, [variantValues], (err) => {
                if (err) {
                    return res.status(500).json({ message: 'Product created, but failed to insert variants', error: err.message, productId });
                }
                res.status(201).json({
                    message: 'Product and variants created successfully',
                    productId: productId
                });
            });
        } else {
            res.status(201).json({
                message: 'Product created successfully without variants',
                productId: productId
            });
        }
    });
});

// 5. PUT /api/products/:id -> Update product details (Seller Only, owner check)
app.put('/api/products/:id', verifyToken, (req, res) => {
    if (req.user.role !== 'seller') {
        return res.status(403).json({ message: 'Forbidden: Only sellers can update products' });
    }

    const productId = req.params.id;
    const { name, description, image_url, category, is_active } = req.body;

    // Verify product ownership
    const checkQuery = 'SELECT seller_id FROM products WHERE id = ?';
    db.query(checkQuery, [productId], (err, checkResults) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (checkResults.length === 0) {
            return res.status(404).json({ message: 'Product not found' });
        }
        if (checkResults[0].seller_id !== req.user.id) {
            return res.status(403).json({ message: 'Forbidden: This product does not belong to you' });
        }

        // Perform the update
        const updateQuery = `
            UPDATE products 
            SET name = COALESCE(?, name), 
                description = COALESCE(?, description), 
                image_url = COALESCE(?, image_url),
                category = COALESCE(?, category),
                is_active = COALESCE(?, is_active)
            WHERE id = ?
        `;
        const values = [
            name || null, 
            description || null, 
            image_url || null, 
            category || null, 
            is_active !== undefined ? is_active : null,
            productId
        ];

        db.query(updateQuery, values, (err, results) => {
            if (err) {
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            res.status(200).json({ message: 'Product updated successfully' });
        });
    });
});

// 6. DELETE /api/products/:id -> Delete a product (Seller Only, owner check)
app.delete('/api/products/:id', verifyToken, (req, res) => {
    if (req.user.role !== 'seller') {
        return res.status(403).json({ message: 'Forbidden: Only sellers can delete products' });
    }

    const productId = req.params.id;

    // Verify product ownership
    const checkQuery = 'SELECT seller_id FROM products WHERE id = ? AND is_deleted = 0';
    db.query(checkQuery, [productId], (err, checkResults) => {
        if (err) {
            console.error('[DELETE PRODUCT ERROR] Check ownership query failed:', err);
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (checkResults.length === 0) {
            return res.status(404).json({ message: 'Product not found' });
        }
        if (checkResults[0].seller_id !== req.user.id) {
            return res.status(403).json({ message: 'Forbidden: This product does not belong to you' });
        }

        // Soft delete the product
        const softDeleteProductQuery = 'UPDATE products SET is_deleted = 1 WHERE id = ?';
        db.query(softDeleteProductQuery, [productId], (err) => {
            if (err) {
                console.error('[DELETE PRODUCT ERROR] Soft delete products query failed:', err);
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            
            // Soft delete all product variants
            const softDeleteVariantsQuery = 'UPDATE product_variants SET is_deleted = 1 WHERE product_id = ?';
            db.query(softDeleteVariantsQuery, [productId], (err) => {
                if (err) {
                    console.error('[DELETE PRODUCT ERROR] Soft delete variants query failed:', err);
                    return res.status(500).json({ message: 'Database error', error: err.message });
                }
                res.status(200).json({ message: 'Product deleted successfully' });
            });
        });
    });
});

// 6.1. POST /api/products/:product_id/variants -> Add product variant (Seller Only)
app.post('/api/products/:product_id/variants', verifyToken, (req, res) => {
    if (req.user.role !== 'seller') {
        return res.status(403).json({ message: 'Forbidden: Only sellers can manage variants' });
    }

    const productId = req.params.product_id;
    const { size_name, weight_gram, price, stock, sku, is_available } = req.body;

    if (!size_name || price === undefined) {
        return res.status(400).json({ message: 'Size name and price are required' });
    }

    // Verify product ownership
    const checkQuery = 'SELECT seller_id FROM products WHERE id = ?';
    db.query(checkQuery, [productId], (err, checkResults) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (checkResults.length === 0) {
            return res.status(404).json({ message: 'Product not found' });
        }
        if (checkResults[0].seller_id !== req.user.id) {
            return res.status(403).json({ message: 'Forbidden: This product does not belong to you' });
        }

        const insertQuery = `
            INSERT INTO product_variants (product_id, size_name, weight_gram, price, stock, sku, is_available)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        `;
        const values = [
            productId,
            size_name,
            weight_gram || null,
            parseInt(price),
            stock !== undefined ? parseInt(stock) : 0,
            sku || null,
            is_available !== undefined ? is_available : true
        ];

        db.query(insertQuery, values, (err, results) => {
            if (err) {
                if (err.code === 'ER_DUP_ENTRY') {
                    return res.status(400).json({ message: 'SKU (Kode Unik) sudah digunakan oleh varian lain' });
                }
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            res.status(201).json({
                message: 'Variant added successfully',
                variantId: results.insertId
            });
        });
    });
});

// 6.2. PUT /api/products/variants/:variant_id -> Update product variant (Seller Only)
app.put('/api/products/variants/:variant_id', verifyToken, (req, res) => {
    if (req.user.role !== 'seller') {
        return res.status(403).json({ message: 'Forbidden: Only sellers can manage variants' });
    }

    const variantId = req.params.variant_id;
    const { size_name, weight_gram, price, stock, sku, is_available } = req.body;

    // Verify ownership of the product this variant belongs to
    const checkQuery = `
        SELECT p.seller_id 
        FROM product_variants pv
        JOIN products p ON pv.product_id = p.id
        WHERE pv.id = ?
    `;
    db.query(checkQuery, [variantId], (err, checkResults) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (checkResults.length === 0) {
            return res.status(404).json({ message: 'Variant not found' });
        }
        if (checkResults[0].seller_id !== req.user.id) {
            return res.status(403).json({ message: 'Forbidden: This product variant does not belong to you' });
        }

        const updateQuery = `
            UPDATE product_variants 
            SET size_name = COALESCE(?, size_name),
                weight_gram = COALESCE(?, weight_gram),
                price = COALESCE(?, price),
                stock = COALESCE(?, stock),
                sku = COALESCE(?, sku),
                is_available = COALESCE(?, is_available)
            WHERE id = ?
        `;
        const values = [
            size_name || null,
            weight_gram !== undefined && weight_gram !== null ? parseInt(weight_gram) : null,
            price !== undefined && price !== null ? parseInt(price) : null,
            stock !== undefined && stock !== null ? parseInt(stock) : null,
            sku || null,
            is_available !== undefined && is_available !== null ? is_available : null,
            variantId
        ];

        db.query(updateQuery, values, (err) => {
            if (err) {
                if (err.code === 'ER_DUP_ENTRY') {
                    return res.status(400).json({ message: 'SKU (Kode Unik) sudah digunakan oleh varian lain' });
                }
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            res.status(200).json({ message: 'Variant updated successfully' });
        });
    });
});

// 6.3. DELETE /api/products/variants/:variant_id -> Delete product variant (Seller Only)
app.delete('/api/products/variants/:variant_id', verifyToken, (req, res) => {
    if (req.user.role !== 'seller') {
        return res.status(403).json({ message: 'Forbidden: Only sellers can manage variants' });
    }

    const variantId = req.params.variant_id;

    // Verify ownership of the product this variant belongs to
    const checkQuery = `
        SELECT p.seller_id 
        FROM product_variants pv
        JOIN products p ON pv.product_id = p.id
        WHERE pv.id = ? AND pv.is_deleted = 0
    `;
    db.query(checkQuery, [variantId], (err, checkResults) => {
        if (err) {
            console.error('[DELETE VARIANT ERROR] Check ownership query failed:', err);
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (checkResults.length === 0) {
            return res.status(404).json({ message: 'Variant not found' });
        }
        if (checkResults[0].seller_id !== req.user.id) {
            return res.status(403).json({ message: 'Forbidden: This product variant does not belong to you' });
        }

        const softDeleteQuery = 'UPDATE product_variants SET is_deleted = 1 WHERE id = ?';
        db.query(softDeleteQuery, [variantId], (err) => {
            if (err) {
                console.error('[DELETE VARIANT ERROR] Soft delete query failed:', err);
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            res.status(200).json({ message: 'Variant deleted successfully' });
        });
    });
});

// --- ORDERS & FCM ENDPOINTS ---

// 7. POST /api/orders -> Buyer places an order, triggers FCM to seller and WebSockets broadcast
app.post('/api/orders', verifyToken, (req, res) => {
    const { product_id, variant_id, quantity, address_id, notes, payment_method, delivery_fee, total_amount, grand_total, transaction_id } = req.body;
    const orderQty = quantity !== undefined ? parseInt(quantity) : 1;

    if (!product_id || !variant_id) {
        return res.status(400).json({ message: 'Product ID and Variant ID are required' });
    }

    // Get variant info
    const variantQuery = 'SELECT * FROM product_variants WHERE id = ? AND product_id = ?';
    db.query(variantQuery, [variant_id, product_id], (err, variantResults) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (variantResults.length === 0) {
            return res.status(404).json({ message: 'Product variant not found' });
        }

        const variant = variantResults[0];
        if (variant.stock < orderQty) {
            return res.status(400).json({ message: `Insufficient stock. Available: ${variant.stock}` });
        }

        // Get product info
        const productQuery = 'SELECT seller_id, name FROM products WHERE id = ?';
        db.query(productQuery, [product_id], (err, productResults) => {
            if (err) {
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            if (productResults.length === 0) {
                return res.status(404).json({ message: 'Product not found' });
            }

            const product = productResults[0];
            const sellerId = product.seller_id;
            const productName = product.name;

            // Insert into orders table with variant details and pricing
            const insertOrderQuery = `
                INSERT INTO orders (buyer_id, seller_id, product_id, variant_id, variant_size, price, quantity, status, address_id, notes, payment_method, delivery_fee, total_amount, grand_total, transaction_id) 
                VALUES (?, ?, ?, ?, ?, ?, ?, 'pending', ?, ?, ?, ?, ?, ?, ?)
            `;
            db.query(insertOrderQuery, [
                req.user.id, 
                sellerId, 
                product_id, 
                variant_id, 
                variant.size_name, 
                variant.price, 
                orderQty, 
                address_id || null,
                notes || null,
                payment_method || 'COD',
                delivery_fee !== undefined ? parseInt(delivery_fee) : 0,
                total_amount !== undefined ? parseInt(total_amount) : (variant.price * orderQty),
                grand_total !== undefined ? parseInt(grand_total) : (variant.price * orderQty),
                transaction_id || null
            ], (err, orderResults) => {
                if (err) {
                    return res.status(500).json({ message: 'Database error', error: err.message });
                }
                const orderId = orderResults.insertId;

                // Decrement variant stock
                const updateStockQuery = 'UPDATE product_variants SET stock = stock - ? WHERE id = ?';
                db.query(updateStockQuery, [orderQty, variant_id], (err) => {
                    if (err) console.error('Failed to update variant stock:', err.message);
                });

                // Helper to send FCM notification and respond
                const sendFCMAndRespond = (addressDetails) => {
                    // Retrieve seller's FCM token from users
                    const sellerQuery = 'SELECT fcm_token FROM users WHERE id = ?';
                    db.query(sellerQuery, [sellerId], (err, sellerResults) => {
                        if (!err && sellerResults.length > 0) {
                            const sellerFcmToken = sellerResults[0].fcm_token;
                            if (sellerFcmToken) {
                                let fcmBody = `Pesanan baru untuk produk ${productName} (${variant.size_name})`;
                                if (addressDetails) {
                                    fcmBody += ` ke alamat ${addressDetails.receiver_name} (${addressDetails.city})`;
                                }
                                
                                // Send FCM Push Notification (non-blocking)
                                sendNotification(
                                    sellerFcmToken,
                                    'Pesanan Baru',
                                    fcmBody,
                                    { 
                                        orderId: orderId.toString(), 
                                        productId: product_id.toString(),
                                        variantId: variant_id.toString(),
                                        receiverName: addressDetails ? addressDetails.receiver_name : '',
                                        phone: addressDetails ? addressDetails.phone_number : '',
                                        addressLine: addressDetails ? addressDetails.address_line : '',
                                        city: addressDetails ? addressDetails.city : '',
                                        district: addressDetails ? addressDetails.district : '',
                                        postalCode: addressDetails ? addressDetails.postal_code : ''
                                    }
                                ).catch(fcmErr => {
                                    console.error('FCM trigger error:', fcmErr.message);
                                });
                            }
                        }
                    });
                };

                // Retrieve address details if address_id is provided
                if (address_id) {
                    const addressQuery = 'SELECT * FROM addresses WHERE id = ?';
                    db.query(addressQuery, [address_id], (err, addressResults) => {
                        const addressDetails = (!err && addressResults.length > 0) ? addressResults[0] : null;
                        sendFCMAndRespond(addressDetails);
                    });
                } else {
                    sendFCMAndRespond(null);
                }

                // WebSocket Broadcast to all connected clients
                broadcastNewOrder({
                    id: orderId,
                    buyer_id: req.user.id,
                    seller_id: sellerId,
                    product_id: product_id,
                    product_name: productName,
                    variant_id: variant_id,
                    variant_size: variant.size_name,
                    price: variant.price,
                    quantity: orderQty,
                    address_id: address_id || null,
                    notes: notes || null,
                    payment_method: payment_method || 'COD',
                    delivery_fee: delivery_fee !== undefined ? parseInt(delivery_fee) : 0,
                    total_amount: total_amount !== undefined ? parseInt(total_amount) : (variant.price * orderQty),
                    grand_total: grand_total !== undefined ? parseInt(grand_total) : (variant.price * orderQty),
                    status: 'pending',
                    transaction_id: transaction_id || null,
                    created_at: new Date()
                });

                res.status(201).json({
                    message: 'Order created successfully',
                    orderId: orderId
                });
            });
        });
    });
});

// 8. GET /api/orders/seller/:seller_id -> Get order list for a specific seller
app.get('/api/orders/seller/:seller_id', verifyToken, (req, res) => {
    const sellerId = parseInt(req.params.seller_id);
    
    // Authorization check: User must be a seller and can only view their own orders
    if (req.user.role !== 'seller' || req.user.id !== sellerId) {
        return res.status(403).json({ message: 'Forbidden: Access denied' });
    }

    const query = `
        SELECT 
            o.*, 
            p.name AS product_name, 
            u.name AS buyer_name,
            u.email AS buyer_email,
            u.phone AS buyer_phone,
            a.receiver_name AS address_receiver_name,
            a.phone_number AS address_phone_number,
            a.address_line AS address_line,
            a.city AS address_city,
            a.district AS address_district,
            a.postal_code AS address_postal_code,
            a.notes AS address_notes
        FROM orders o 
        JOIN products p ON o.product_id = p.id 
        JOIN users u ON o.buyer_id = u.id 
        LEFT JOIN addresses a ON o.address_id = a.id
        WHERE o.seller_id = ?
        ORDER BY o.created_at DESC
    `;
    db.query(query, [sellerId], (err, results) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        res.status(200).json(results);
    });
});

// 9. GET /api/orders/buyer/:buyer_id -> Get order history for a specific buyer
app.get('/api/orders/buyer/:buyer_id', verifyToken, (req, res) => {
    const buyerId = parseInt(req.params.buyer_id);

    // Authorization check: User must be the buyer to view their own order history
    if (req.user.id !== buyerId) {
        return res.status(403).json({ message: 'Forbidden: Access denied' });
    }

    const query = `
        SELECT 
            o.*, 
            p.name AS product_name, 
            u.name AS seller_name,
            u.email AS seller_email,
            u.phone AS seller_phone,
            ub.name AS buyer_name,
            ub.email AS buyer_email,
            ub.phone AS buyer_phone,
            a.receiver_name AS address_receiver_name,
            a.phone_number AS address_phone_number,
            a.address_line AS address_line,
            a.city AS address_city,
            a.district AS address_district,
            a.postal_code AS address_postal_code,
            a.notes AS address_notes
        FROM orders o 
        JOIN products p ON o.product_id = p.id 
        JOIN users u ON o.seller_id = u.id 
        JOIN users ub ON o.buyer_id = ub.id
        LEFT JOIN addresses a ON o.address_id = a.id
        WHERE o.buyer_id = ?
        ORDER BY o.created_at DESC
    `;
    db.query(query, [buyerId], (err, results) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        res.status(200).json(results);
    });
});

// 10. PUT /api/orders/:id -> Update order status (Seller Only, ownership check, sends FCM to buyer)
app.put('/api/orders/:id', verifyToken, (req, res) => {
    if (req.user.role !== 'seller') {
        return res.status(403).json({ message: 'Forbidden: Only sellers can update order status' });
    }

    const orderId = req.params.id;
    const { status } = req.body;

    if (!status) {
        return res.status(400).json({ message: 'Status is required' });
    }

    // Check if order exists and belongs to this seller
    const checkQuery = `
        SELECT o.seller_id, o.buyer_id, o.delivery_fee, o.transaction_id, p.name AS product_name 
        FROM orders o 
        JOIN products p ON o.product_id = p.id 
        WHERE o.id = ?
    `;
    db.query(checkQuery, [orderId], (err, results) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (results.length === 0) {
            return res.status(404).json({ message: 'Order not found' });
        }

        const order = results[0];
        if (order.seller_id !== req.user.id) {
            return res.status(403).json({ message: 'Forbidden: This order does not belong to you' });
        }

        // Update status in orders table (update all items in same transaction if grouped)
        const updateQuery = order.transaction_id
            ? 'UPDATE orders SET status = ? WHERE transaction_id = ?'
            : 'UPDATE orders SET status = ? WHERE id = ?';
        const updateParam = order.transaction_id ? order.transaction_id : orderId;

        db.query(updateQuery, [status, updateParam], (err) => {
            if (err) {
                return res.status(500).json({ message: 'Database error', error: err.message });
            }

            const title = 'Status Pesanan Diperbarui';
            const formattedOngkir = order.delivery_fee ? `Rp ${order.delivery_fee.toLocaleString('id-ID')}` : 'Rp 0';
            const body = `Pesanan Anda untuk ${order.product_name} kini berstatus: ${status} (Ongkir: ${formattedOngkir})`;

            // Save notification to database for the buyer's in-app notification center
            const insertNotifQuery = `
                INSERT INTO notifications (buyer_id, seller_id, title, body, type) 
                VALUES (?, ?, ?, ?, 'order')
            `;
            db.query(insertNotifQuery, [order.buyer_id, order.seller_id, title, body], (notifErr) => {
                if (notifErr) {
                    console.error('[DATABASE ERROR] Failed to save order status notification:', notifErr.message);
                }
            });

            // Retrieve buyer's FCM token from users
            const buyerQuery = 'SELECT fcm_token FROM users WHERE id = ?';
            db.query(buyerQuery, [order.buyer_id], (err, buyerResults) => {
                if (!err && buyerResults.length > 0) {
                    const buyerFcmToken = buyerResults[0].fcm_token;
                    if (buyerFcmToken) {
                        // Send FCM Push Notification to buyer (non-blocking)
                        // Note: FCM custom data values must be strings
                        sendNotification(
                            buyerFcmToken,
                            title,
                            body,
                            { orderId: orderId.toString(), status: status, type: 'order' }
                        ).catch(fcmErr => {
                            console.error('FCM trigger error:', fcmErr.message);
                        });
                    }
                }
            });

            res.status(200).json({ message: 'Order status updated successfully' });
        });
    });
});


// --- NEW ENDPOINTS: FORGOT PASSWORD, ADDRESSES & SHIPPING COST ---

// 1. Reset Password Endpoint (POST /api/auth/reset-password)
app.post('/api/auth/reset-password', (req, res) => {
    const { email, newPassword } = req.body;

    if (!email || !newPassword) {
        return res.status(400).json({ message: 'Email and new password are required' });
    }

    // Validate password strength
    const passwordError = validatePassword(newPassword);
    if (passwordError) {
        return res.status(400).json({ message: passwordError });
    }

    const checkQuery = 'SELECT id FROM users WHERE email = ?';
    db.query(checkQuery, [email], (err, results) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        if (results.length === 0) {
            return res.status(404).json({ message: 'Email tidak terdaftar' });
        }

        const updateQuery = 'UPDATE users SET password = ? WHERE email = ?';
        db.query(updateQuery, [newPassword, email], (err) => {
            if (err) {
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            res.status(200).json({ message: 'Password berhasil direset' });
        });
    });
});

// 2. GET /api/addresses/:user_id -> Fetch all addresses for a user
app.get('/api/addresses/:user_id', verifyToken, (req, res) => {
    const userId = req.params.user_id;
    if (req.user.id !== parseInt(userId)) {
        return res.status(403).json({ message: 'Forbidden' });
    }
    const query = 'SELECT * FROM addresses WHERE user_id = ? ORDER BY is_default DESC, id DESC';
    db.query(query, [userId], (err, results) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        res.status(200).json(results);
    });
});

// 3. POST /api/addresses -> Add new address
app.post('/api/addresses', verifyToken, (req, res) => {
    const { label, receiver_name, phone_number, address_line, city, district, postal_code, is_default } = req.body;
    const userId = req.user.id;

    if (!label || !receiver_name || !phone_number || !address_line || !city || !district || !postal_code) {
        return res.status(400).json({ message: 'All fields are required' });
    }

    const defaultFlag = is_default ? 1 : 0;

    const insertAddress = () => {
        const query = 'INSERT INTO addresses (user_id, label, receiver_name, phone_number, address_line, city, district, postal_code, is_default) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)';
        db.query(query, [userId, label, receiver_name, phone_number, address_line, city, district, postal_code, defaultFlag], (err, results) => {
            if (err) {
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            res.status(201).json({
                message: 'Address added successfully',
                addressId: results.insertId
            });
        });
    };

    if (defaultFlag === 1) {
        const resetQuery = 'UPDATE addresses SET is_default = 0 WHERE user_id = ?';
        db.query(resetQuery, [userId], (err) => {
            if (err) {
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            insertAddress();
        });
    } else {
        insertAddress();
    }
});

// 4. PUT /api/addresses/:id -> Update address
app.put('/api/addresses/:id', verifyToken, (req, res) => {
    const addressId = req.params.id;
    const userId = req.user.id;
    const { label, receiver_name, phone_number, address_line, city, district, postal_code, is_default } = req.body;

    if (!label || !receiver_name || !phone_number || !address_line || !city || !district || !postal_code) {
        return res.status(400).json({ message: 'All fields are required' });
    }

    const defaultFlag = is_default ? 1 : 0;

    const updateAddress = () => {
        const query = 'UPDATE addresses SET label = ?, receiver_name = ?, phone_number = ?, address_line = ?, city = ?, district = ?, postal_code = ?, is_default = ? WHERE id = ? AND user_id = ?';
        db.query(query, [label, receiver_name, phone_number, address_line, city, district, postal_code, defaultFlag, addressId, userId], (err) => {
            if (err) {
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            res.status(200).json({ message: 'Address updated successfully' });
        });
    };

    if (defaultFlag === 1) {
        const resetQuery = 'UPDATE addresses SET is_default = 0 WHERE user_id = ?';
        db.query(resetQuery, [userId], (err) => {
            if (err) {
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            updateAddress();
        });
    } else {
        updateAddress();
    }
});

// 5. DELETE /api/addresses/:id -> Delete address
app.delete('/api/addresses/:id', verifyToken, (req, res) => {
    const addressId = req.params.id;
    const userId = req.user.id;

    const query = 'DELETE FROM addresses WHERE id = ? AND user_id = ?';
    db.query(query, [addressId, userId], (err) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        res.status(200).json({ message: 'Address deleted successfully' });
    });
});

// 6. PUT /api/addresses/:id/default -> Set address as default/utama
app.put('/api/addresses/:id/default', verifyToken, (req, res) => {
    const addressId = req.params.id;
    const userId = req.user.id;

    const resetQuery = 'UPDATE addresses SET is_default = 0 WHERE user_id = ?';
    db.query(resetQuery, [userId], (err) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        const setDefaultQuery = 'UPDATE addresses SET is_default = 1 WHERE id = ? AND user_id = ?';
        db.query(setDefaultQuery, [addressId, userId], (err) => {
            if (err) {
                return res.status(500).json({ message: 'Database error', error: err.message });
            }
            res.status(200).json({ message: 'Address set as default' });
        });
    });
});

// 7. POST /api/shipping/cost -> Calculate shipping cost
app.post('/api/shipping/cost', verifyToken, (req, res) => {
    const { city, totalAmount } = req.body;
    
    if (totalAmount !== undefined && parseInt(totalAmount) >= 100000) {
        return res.status(200).json({ cost: 0 });
    }

    if (!city) {
        return res.status(400).json({ message: 'City is required for shipping cost calculation' });
    }

    const cityLower = city.toLowerCase();
    let cost = 20000; // default luar kota
    if (cityLower.includes('sleman') || cityLower.includes('jogja') || cityLower.includes('yogyakarta') || cityLower.includes('bantul') || cityLower.includes('kulon progo') || cityLower.includes('gunung kidul')) {
        cost = 10000; // dalam kota
    } else if (cityLower.includes('jakarta') || cityLower.includes('bandung') || cityLower.includes('semarang') || cityLower.includes('surabaya') || cityLower.includes('solo') || cityLower.includes('malang')) {
        cost = 20000; // luar kota
    } else {
        cost = 30000; // luar pulau / kota lain
    }

    res.status(200).json({ cost });
});

// --- NOTIFICATION ENDPOINTS ---

// GET /api/notifications/buyer/:buyer_id -> Get notifications list for buyer
app.get('/api/notifications/buyer/:buyer_id', verifyToken, (req, res) => {
    const buyerId = parseInt(req.params.buyer_id);
    if (req.user.id !== buyerId) {
        return res.status(403).json({ message: 'Forbidden: Access denied' });
    }

    const query = `
        SELECT n.*, u.name AS seller_name 
        FROM notifications n
        JOIN users u ON n.seller_id = u.id
        WHERE n.buyer_id = ? OR n.buyer_id IS NULL
        ORDER BY n.created_at DESC
    `;
    db.query(query, [buyerId], (err, results) => {
        if (err) {
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        res.status(200).json(results);
    });
});

// PUT /api/notifications/read -> Mark all notifications as read for the authenticated buyer
app.put('/api/notifications/read', verifyToken, (req, res) => {
    const query = 'UPDATE notifications SET is_read = 1 WHERE buyer_id = ? OR buyer_id IS NULL';
    db.query(query, [req.user.id], (err) => {
        if (err) {
            console.error('[MARK READ NOTIFICATIONS ERROR]', err);
            return res.status(500).json({ message: 'Database error', error: err.message });
        }
        res.status(200).json({ message: 'Notifications marked as read' });
    });
});

// POST /api/notifications/send -> Send a promo or direct notification (Seller Only)
app.post('/api/notifications/send', verifyToken, (req, res) => {
    if (req.user.role !== 'seller') {
        return res.status(403).json({ message: 'Forbidden: Only sellers can send notifications' });
    }

    const sellerId = req.user.id;
    const { buyer_id, title, body, type } = req.body;
    const targetBuyerId = buyer_id ? parseInt(buyer_id) : null;
    const notifType = type || 'promo';

    if (!title || !body) {
        return res.status(400).json({ message: 'Title and body are required' });
    }

    // 1. Save notification to database
    const insertQuery = `
        INSERT INTO notifications (buyer_id, seller_id, title, body, type) 
        VALUES (?, ?, ?, ?, ?)
    `;
    db.query(insertQuery, [targetBuyerId, sellerId, title, body, notifType], (err, result) => {
        if (err) {
            return res.status(500).json({ message: 'Database error while saving notification', error: err.message });
        }

        // 2. Dispatch Push Notification via FCM helper
        if (targetBuyerId) {
            // Send direct message to specific buyer
            const tokenQuery = 'SELECT fcm_token FROM users WHERE id = ?';
            db.query(tokenQuery, [targetBuyerId], (err, rows) => {
                if (!err && rows.length > 0 && rows[0].fcm_token) {
                    sendNotification(rows[0].fcm_token, title, body, { type: notifType })
                        .catch(e => console.error('FCM Send error:', e.message));
                }
            });
        } else {
            // Broadcast promo message to all buyers
            const tokensQuery = "SELECT fcm_token FROM users WHERE role = 'buyer' AND fcm_token IS NOT NULL";
            db.query(tokensQuery, (err, rows) => {
                if (!err && rows.length > 0) {
                    rows.forEach(row => {
                        if (row.fcm_token) {
                            sendNotification(row.fcm_token, title, body, { type: notifType })
                                .catch(e => console.error('FCM Broadcast error:', e.message));
                        }
                    });
                }
            });
        }

        res.status(201).json({ 
            message: 'Notification sent and saved successfully', 
            notificationId: result.insertId 
        });
    });
});

// Start Express HTTP Server and WebSockets sharing PORT 8081
const server = app.listen(PORT, () => {
    console.log(`[STARTUP] HTTP Server: SUCCESS - Running on port ${PORT}`);
});

wss = new WebSocket.Server({ server });
console.log(`[STARTUP] WebSocket Server: SUCCESS - Running and sharing port ${PORT}`);

// Track WebSocket clients
wss.on('connection', (ws) => {
    console.log('WS: Client connected');
    ws.on('close', () => {
        console.log('WS: Client disconnected');
    });
});
