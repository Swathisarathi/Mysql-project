-- What is the total revenue generated from all rentals in the database?
select sum(amount) as total_revenue from payment;
-- How many rentals were made in each month_name? 
select monthname(rental_date) as rental_dates,
count(*) as total_revenue from rental
group by rental_dates order by total_revenue;
-- What is the rental rate of the film with the longest title in the database? 
Select title, rental_rate
from film
where CHAR_LENGTH(title) = (select MAX(CHAR_LENGTH(title))from film);
-- What is the average rental rate for films that were taken from the last 30 days from the date("2005-05-05 22:04:30")? 
SELECT 
    AVG(f.rental_rate) AS average_rental_rate
FROM 
    rental r
JOIN 
    inventory i ON r.inventory_id = i.inventory_id
JOIN 
    film f ON i.film_id = f.film_id
WHERE 
    r.rental_date BETWEEN (SELECT MAX(rental_date) FROM rental) - INTERVAL 30 DAY
                      AND (SELECT MAX(rental_date) FROM rental);

-- What is the most popular category of films in terms of the number of rentals? 
SELECT 
    c.name AS category_name,
    COUNT(*) AS total_rentals
FROM 
    rental r
JOIN 
    inventory i ON r.inventory_id = i.inventory_id
JOIN 
    film f ON i.film_id = f.film_id
JOIN 
    film_category fc ON f.film_id = fc.film_id
JOIN 
    category c ON fc.category_id = c.category_id
GROUP BY 
    c.name
ORDER BY 
    total_rentals DESC
LIMIT 1;

-- Find the longest movie duration from the list of films that have not been rented by any customer. 
SELECT 
    MAX(f.length) AS longest_unrented_movie_duration
FROM 
    film f
WHERE 
    f.film_id NOT IN (
        SELECT DISTINCT i.film_id
        FROM rental r
        JOIN inventory i ON r.inventory_id = i.inventory_id
    );
    
-- What is the average rental rate for films, broken down by category? 
SELECT 
    c.name AS category_name,
    AVG(f.rental_rate) AS average_rental_rate
FROM 
    film f
JOIN 
    film_category fc ON f.film_id = fc.film_id
JOIN 
    category c ON fc.category_id = c.category_id
GROUP BY 
    c.name
ORDER BY 
    average_rental_rate DESC;

-- What is the total revenue generated from rentals for each actor in the database? 
SELECT 
    a.actor_id,
    CONCAT(a.first_name, ' ', a.last_name) AS actor_name,
    SUM(p.amount) AS total_revenue
FROM 
    actor a
JOIN 
    film_actor fa ON a.actor_id = fa.actor_id
JOIN 
    film f ON fa.film_id = f.film_id
JOIN 
    inventory i ON f.film_id = i.film_id
JOIN 
    rental r ON i.inventory_id = r.inventory_id
JOIN 
    payment p ON r.rental_id = p.rental_id
GROUP BY 
    a.actor_id, actor_name
ORDER BY 
    total_revenue DESC;
-- Show all the actresses who worked in a film having a "Wrestler" in the description. 
SELECT 
    a.actor_id,
    CONCAT(a.first_name, ' ', a.last_name) AS actress_name
FROM 
    actor a
JOIN 
    film_actor fa ON a.actor_id = fa.actor_id
JOIN 
    film f ON fa.film_id = f.film_id
WHERE 
    f.description LIKE '%Wrestler%';
    
-- Which customers have rented the same film more than once? 
SELECT 
    r.customer_id,
    f.film_id,
    f.title,
    COUNT(*) AS times_rented
FROM 
    rental r
JOIN 
    inventory i ON r.inventory_id = i.inventory_id
JOIN 
    film f ON i.film_id = f.film_id
GROUP BY 
    r.customer_id, f.film_id
HAVING 
    COUNT(*) > 1
ORDER BY 
    times_rented DESC;

-- How many films in the comedy category have a rental rate higher than the average rental rate?
SELECT 
    COUNT(*) AS comedy_films_above_average
FROM 
    film f
JOIN 
    film_category fc ON f.film_id = fc.film_id
JOIN 
    category c ON fc.category_id = c.category_id
WHERE 
    c.name = 'Comedy'
    AND f.rental_rate > (
        SELECT AVG(rental_rate)
        FROM film
    );
    
-- Which films have been rented the most by customers living in each city? 
WITH film_rentals_per_city AS (
    SELECT 
        ci.city,
        f.title,
        COUNT(*) AS rental_count,
        ROW_NUMBER() OVER (PARTITION BY ci.city ORDER BY COUNT(*) DESC) AS rn
    FROM 
        rental r
    JOIN 
        customer cu ON r.customer_id = cu.customer_id
    JOIN 
        address a ON cu.address_id = a.address_id
    JOIN 
        city ci ON a.city_id = ci.city_id
    JOIN 
        inventory i ON r.inventory_id = i.inventory_id
    JOIN 
        film f ON i.film_id = f.film_id
    GROUP BY 
        ci.city, f.title
)
SELECT 
    city,
    title AS most_rented_film,
    rental_count
FROM 
    film_rentals_per_city
WHERE 
    rn = 1
ORDER BY 
    city;
-- What is the total amount spent by customers whose rental payments exceed $200? 
SELECT 
    SUM(total_amount) AS total_spent_by_high_paying_customers
FROM (
    SELECT 
        customer_id,
        SUM(amount) AS total_amount
    FROM 
        payment
    GROUP BY 
        customer_id
    HAVING 
        SUM(amount) > 200
) AS high_payers;

-- 	Display the fields which are having foreign key constraints related to the "rental" table. [Hint: using Information_schema] 
SELECT 
    TABLE_NAME,
    COLUMN_NAME,
    CONSTRAINT_NAME,
    REFERENCED_TABLE_NAME,
    REFERENCED_COLUMN_NAME
FROM 
    information_schema.KEY_COLUMN_USAGE
WHERE 
    TABLE_SCHEMA = 'sakila'
    AND TABLE_NAME = 'rental'
    AND REFERENCED_TABLE_NAME IS NOT NULL;

-- Create a View for the total revenue generated by each staff member, broken down by store city with the country name. 
CREATE VIEW staff_revenue_by_location AS
SELECT 
    s.staff_id,
    CONCAT(s.first_name, ' ', s.last_name) AS staff_name,
    ci.city AS store_city,
    co.country AS country,
    SUM(p.amount) AS total_revenue
FROM 
    payment p
JOIN 
    staff s ON p.staff_id = s.staff_id
JOIN 
    store st ON s.store_id = st.store_id
JOIN 
    address a ON st.address_id = a.address_id
JOIN 
    city ci ON a.city_id = ci.city_id
JOIN 
    country co ON ci.country_id = co.country_id
GROUP BY 
    s.staff_id, staff_name, ci.city, co.country;

/*Create a view based on rental information consisting of visiting_day,
customer_name, the title of the film,  no_of_rental_days, the amount paid by the customer along with the percentage of customer spending. */
CREATE OR REPLACE VIEW rental_summary_view AS
SELECT 
    DATE(r.rental_date) AS visiting_day,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    f.title AS film_title,
    DATEDIFF(r.return_date, r.rental_date) AS no_of_rental_days,
    p.amount AS amount_paid,
    ROUND((p.amount / total.total_spent_by_customer) * 100, 2) AS percentage_of_customer_spending
FROM 
    rental r
JOIN 
    customer c ON r.customer_id = c.customer_id
JOIN 
    inventory i ON r.inventory_id = i.inventory_id
JOIN 
    film f ON i.film_id = f.film_id
JOIN 
    payment p ON r.rental_id = p.rental_id
JOIN (
    SELECT 
        customer_id,
        SUM(amount) AS total_spent_by_customer
    FROM 
        payment
    GROUP BY 
        customer_id
) AS total ON p.customer_id = total.customer_id
WHERE r.return_date IS NOT NULL;
SELECT * FROM rental_summary_view LIMIT 5;

-- Display the customers who paid 50% of their total rental costs within one day. 
SELECT 
    c.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    DATE(p.payment_date) AS payment_day,
    SUM(p.amount) AS amount_paid_in_one_day,
    total.total_payment AS total_amount_paid,
    ROUND((SUM(p.amount) / total.total_payment) * 100, 2) AS percentage_paid
FROM 
    payment p
JOIN 
    customer c ON p.customer_id = c.customer_id
JOIN (
    SELECT 
        customer_id,
        SUM(amount) AS total_payment
    FROM 
        payment
    GROUP BY 
        customer_id
) total ON p.customer_id = total.customer_id
GROUP BY 
    c.customer_id, DATE(p.payment_date), c.first_name, c.last_name, total.total_payment
ORDER BY 
    percentage_paid DESC 
LIMIT 10;
