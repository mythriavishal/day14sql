use day14sql;


CREATE TABLE Products (
    product_id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100),
    price DECIMAL(10,2),
    stock_quantity INT,
    status VARCHAR(20) DEFAULT 'Available'
);

CREATE TABLE Inventory_Audit (
    audit_id INT PRIMARY KEY AUTO_INCREMENT,
    product_id INT,
    action_type VARCHAR(50),
    old_value VARCHAR(100),
    new_value VARCHAR(100),
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);



DELIMITER $$

-- 1. Prevent Negative Stock
CREATE TRIGGER prevent_negative_stock
BEFORE UPDATE ON Products
FOR EACH ROW
BEGIN
    IF NEW.stock_quantity < 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Stock cannot be negative';
    END IF;
END$$


-- 2. Audit Price Changes
CREATE TRIGGER audit_price_changes
AFTER UPDATE ON Products
FOR EACH ROW
BEGIN
    IF OLD.price <> NEW.price THEN
        INSERT INTO Inventory_Audit(product_id, action_type, old_value, new_value)
        VALUES (OLD.product_id, 'PRICE UPDATE', OLD.price, NEW.price);
    END IF;
END$$


-- 3. Auto-Update Status to 'Out of Stock'
CREATE TRIGGER auto_update_status
BEFORE UPDATE ON Products
FOR EACH ROW
BEGIN
    IF NEW.stock_quantity = 0 THEN
        SET NEW.status = 'Out of Stock';
    ELSE
        SET NEW.status = 'Available';
    END IF;
END$$


-- 4. Enforce Uppercase Product Names
CREATE TRIGGER enforce_uppercase_name
BEFORE INSERT ON Products
FOR EACH ROW
BEGIN
    SET NEW.name = UPPER(NEW.name);
END$$


-- 5. Log New Product Additions
CREATE TRIGGER log_new_product
AFTER INSERT ON Products
FOR EACH ROW
BEGIN
    INSERT INTO Inventory_Audit(product_id, action_type, old_value, new_value)
    VALUES (NEW.product_id, 'NEW PRODUCT', NULL, NEW.name);
END$$


-- 6. Prevent Deletion of Active Products
CREATE TRIGGER prevent_delete_active
BEFORE DELETE ON Products
FOR EACH ROW
BEGIN
    IF OLD.stock_quantity > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Cannot delete product with stock remaining';
    END IF;
END$$


-- 7. Track Deleted Products
CREATE TRIGGER track_deleted_products
AFTER DELETE ON Products
FOR EACH ROW
BEGIN
    INSERT INTO Inventory_Audit(product_id, action_type, old_value, new_value)
    VALUES (OLD.product_id, 'PRODUCT DELETED', OLD.name, NULL);
END$$


-- 8. Minimum Price Enforcement
CREATE TRIGGER minimum_price_check
BEFORE INSERT ON Products
FOR EACH ROW
BEGIN
    IF NEW.price < 1.00 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Price must be at least $1.00';
    END IF;
END$$


-- Also enforce minimum price on UPDATE
CREATE TRIGGER minimum_price_update_check
BEFORE UPDATE ON Products
FOR EACH ROW
BEGIN
    IF NEW.price < 1.00 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Price must be at least $1.00';
    END IF;
END$$


-- 9. Record Stock Replenishment
CREATE TRIGGER log_stock_replenishment
AFTER UPDATE ON Products
FOR EACH ROW
BEGIN
    IF NEW.stock_quantity > OLD.stock_quantity THEN
        INSERT INTO Inventory_Audit(product_id, action_type, old_value, new_value)
        VALUES (OLD.product_id, 'STOCK REPLENISHED',
                OLD.stock_quantity, NEW.stock_quantity);
    END IF;
END$$


-- 10. Prevent Weekend Price Drops
CREATE TRIGGER prevent_weekend_price_drop
BEFORE UPDATE ON Products
FOR EACH ROW
BEGIN
    IF DAYOFWEEK(CURDATE()) IN (1,7)  -- 1=Sunday, 7=Saturday
       AND NEW.price < OLD.price THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Price drops not allowed on weekends';
    END IF;
END$$

DELIMITER ;