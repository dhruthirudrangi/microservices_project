build a microservices-based ride-booking application inspired by Uber, with an interactive map similar to Google Maps, separate customer and driver functionalities, ride booking, fare calculation, driver assignment and cloud deployment.
The objective is to build a fully functional application that can be demonstrated on an Android phone and presented as a software engineering project showcasing mobile development, backend development, databases, microservices and cloud computing.
Below is the complete project specification we're working towards.
1. Project overview
Riider - Transportation Mobile App by Elux Space on Dribbble
Swift Ride Application Design :: Behance
Piqla
14
Ride Booking Application
Microservices-based mobile application
A location-based ride-booking platform that connects customers looking for transportation with drivers who can accept and fulfil ride requests.
The application will have two user roles:
•	Customer: Can search locations, book rides, view estimated fares, track drivers and manage bookings.
•	Driver: Can manage availability, receive ride requests, accept or reject requests, navigate to pickup locations and complete rides.
Both roles will be supported in one Flutter application through role-based interfaces.
2. Complete technology stack
This is the technology stack we've selected for the project.
Layer	Technology	Purpose
Mobile frontend	Flutter	Android application
Programming language	Dart	Flutter development
Backend	FastAPI	REST API development
Backend language	Python	Business logic
Database	PostgreSQL (Neon)	Persistent data storage
ORM	SQLAlchemy	Python-database communication
Data validation	Pydantic	API request validation
Authentication	JWT	Secure authentication
Password security	Argon2	Password hashing
Maps	OpenStreetMap	Interactive map display
Map integration	flutter_map	Flutter map interface
Geocoding	Nominatim	Address and location search
Routing	OSRM	Route calculation
API testing	Swagger UI	API testing
Containerization	Docker	Packaging backend services
Cloud deployment	AWS	Hosting backend services
Why this combination?
•	Flutter provides a single codebase for the mobile application.
•	FastAPI makes it straightforward to create independent REST services.
•	PostgreSQL supports relational data such as users, drivers and rides.
•	OpenStreetMap avoids requiring Google Maps billing for the basic map experience.
•	Docker and AWS let us demonstrate deployment and cloud architecture.
3. Application architecture – Microservices
This is one of the most important parts of the project.
Instead of creating one massive backend, we'll divide the backend into independent services.
System architecture
Flutter Mobile Application
Customer interface + Driver interface
REST API / HTTPS
API Gateway
Request routing, authentication checks and service communication
Auth Service
Registration, login, JWT
Ride Service
Bookings, fares, ride status
Driver Service
Availability, requests, acceptance
PostgreSQL – Neon
Persistent data, with database ownership separated by service
What each microservice does
1. Authentication Service
•	Customer registration.
•	Driver registration.
•	Login and logout.
•	Password hashing.
•	JWT token generation.
•	Role-based access control.
2. Ride Service
•	Create ride requests.
•	Calculate estimated fares.
•	Store pickup and destination.
•	Manage ride status.
•	Cancel rides.
•	Maintain ride history.
3. Driver Service
•	Driver registration details.
•	Online/offline availability.
•	Fetch pending ride requests.
•	Accept or reject rides.
•	Update driver location.
•	Update trip progress.
4. API Gateway
The gateway acts as the entry point for the mobile application.
For example:
•	/auth/* → Auth Service
•	/rides/* → Ride Service
•	/drivers/* → Driver Service
The services will communicate through REST APIs.
For our initial implementation, we can run these services locally on separate ports. Later, we'll containerize and deploy them independently.
4. Customer application – Complete UI and functionality
This is the main user-facing application.
Screen 1: Login and registration
Oxlao-Ride Sharing Mobile App Figma Ui Kit by Oxlao_Inc | ThemeForest
Login screen
React Native Taxi Booking App Template & UI Kit | gluestack market
Registration screen
Functionalities:
•	Name, email and password fields.
•	Select customer or driver role during registration.
•	Validate input fields.
•	Hash passwords using Argon2.
•	Store user information in PostgreSQL.
•	Login using email and password.
•	Generate JWT access tokens.
•	Maintain authenticated user sessions.
After login, the application redirects users to the correct dashboard based on their role.
Screen 2: Customer home screen – Interactive map
Uber Overhauls Its App To Combine Eats and Rides Businesses In One Place
forbes.com
This will be the most important screen in the presentation.
Functionalities:
•	Display an interactive map.
•	Show the customer's current location.
•	Allow users to select pickup locations.
•	Search for destination addresses.
•	Display location suggestions.
•	Place markers on the map.
•	Show pickup and drop locations.
•	Allow map movement and zooming.
We'll use OpenStreetMap tiles through flutter_map.
For location search, we'll use Nominatim.
Screen 3: Pickup and drop selection
【無料/日本語対応】台湾でタクシーを呼びたい時はUberが便利！
nomad-taiwannews.com
Functionalities:
•	Search pickup address.
•	Search destination address.
•	Use current location as pickup.
•	Select locations using map taps.
•	Display both markers.
•	Confirm locations.
•	Calculate route distance.
Example:
Field	Example
Pickup	RV College of Engineering
Destination	Bangalore Palace
Distance	Calculated through OSRM
Estimated duration	Obtained from routing service
Screen 4: Route and ride selection
Shobhit Bakliwal (@shobhitic) on X
x.com
Once the customer selects pickup and destination, the application will display the route.
Functionalities:
•	Draw route between pickup and destination.
•	Display estimated distance.
•	Display estimated travel duration.
•	Show available ride categories.
•	Calculate fare.
•	Allow customers to choose a ride.
Suggested ride categories:
Ride type	Description
Bike	Two-wheeler
Auto	Three-wheeler
Mini	Economy car
Sedan	Standard car
Fare calculation will happen in the backend.
For example, we can use:
\[ \text{Fare} = \text{Base Fare} + (\text{Distance} \times \text{Rate/km}) \]
We can define different rates for different ride categories.
Screen 5: Booking confirmation
mobilityinfotech.com
Functionalities:
•	Display pickup and drop details.
•	Show selected ride category.
•	Show estimated fare.
•	Confirm booking.
•	Create a ride record in PostgreSQL.
•	Set initial status to pending.
The customer will receive a booking confirmation.
Screen 6: Driver assignment and ride tracking
Uber Electric - Uber'de elektrikli araçlarla sürdürülebilir yolculuklar
uber.com
This will be one of the most visually impressive features.
Functionalities:
•	Display assigned driver details.
•	Display driver's vehicle information.
•	Show driver location on the map.
•	Draw route to pickup.
•	Display ride status.
•	Allow ride cancellation.
We can simulate driver movement by periodically updating the driver's marker along a predefined route.
For the initial version, this does not require actual live GPS infrastructure.
Screen 7: Ride completion and history
Flutter Taxi App Template: Ride-hailing UI Source Code - Etsy
Ride completion
5-Day Perth Itinerary + Essential Travel Tips I Wish I Knew
Ride history
Functionalities:
•	Mark ride as completed.
•	Display final fare.
•	Store completed ride information.
•	Display previous bookings.
•	Show pickup and destination.
•	Show ride date and status.
5. Driver application – Complete UI and functionality
The driver uses the same Flutter application but gets a different interface.
Screen 1: Driver dashboard
Introducing Advantage Mode & Standard Mode | Uber Blog
uber.com
Functionalities:
•	Driver profile.
•	Online/offline toggle.
•	Current location.
•	Driver availability.
•	Pending ride requests.
When the driver switches to online, the Driver Service updates their availability.
Screen 2: Incoming ride requests
Even More Flexibility for Drivers in California
uber.com
Functionalities:
•	Display available requests.
•	Pickup address.
•	Destination address.
•	Estimated distance.
•	Estimated fare.
•	Accept or reject ride.
When a driver accepts, the Ride Service updates the booking and associates the driver with that ride.
Screen 3: Active ride
Uber - User Experience Design Portfolio of Simon Pan
simonpan.com
Functionalities:
•	Display passenger and ride details.
•	Navigate to pickup location.
•	Mark driver as arrived.
•	Start ride.
•	Update location.
•	Complete ride.
Screen 4: Driver trip history
How I Consistently Made $500-$700 in Just 2 Days per Week as an Uber Driver | by Tally | Medium
hungrytally.medium.com
Functionalities:
•	Completed rides.
•	Earnings summary.
•	Ride dates.
•	Trip details.
6. End-to-end application workflow
This is how all the features work together.
Complete ride-booking workflow
1.	Customer registers and logs in
Auth Service validates credentials and returns JWT.
2.	Customer opens the map
Flutter obtains location and displays OpenStreetMap.
3.	Customer selects pickup and destination
Nominatim searches addresses and OSRM calculates the route.
4.	Fare is calculated
Ride Service calculates the fare based on distance and ride type.
5.	Customer books a ride
Ride Service creates a pending booking.
6.	Available drivers receive requests
Driver Service retrieves pending requests for available drivers.
7.	Driver accepts the booking
Ride Service assigns the driver and changes the ride status.
8.	Customer tracks the driver
The map displays the driver's location and route.
9.	Driver completes the ride
Ride status changes to completed and the record is saved.
10.	Customer views ride history
Previous bookings are retrieved from PostgreSQL.
7. Database design
We'll have the following main entities.
Table	Important fields
Users	id, name, email, password_hash, role
Drivers	id, user_id, vehicle_type, vehicle_number, availability
Rides	id, customer_id, driver_id, pickup, destination, fare, status
Ride locations	id, ride_id, latitude, longitude, timestamp
Relationships:
•	One customer can have multiple rides.
•	One driver can complete multiple rides.
•	One ride belongs to one customer.
•	One ride can be assigned to one driver.
•	One ride can have multiple location updates.
We'll use SQLAlchemy models and Alembic migrations to manage database changes.
Microservices consideration: Each service should own its data. We can initially use one Neon project and organize separate databases for the services as appropriate, rather than letting all services freely modify the same tables.
8. Deployment and cloud architecture
Our final objective is to deploy the application so it can be demonstrated outside your laptop.
Cloud deployment architecture
Flutter Android APK
AWS Cloud
API Gateway / service entry point
Auth
Docker container
Ride
Docker container
Driver
Docker container
Neon PostgreSQL
Managed cloud database
Deployment technologies:
•	Docker – containerize each service.
•	AWS ECS with Fargate – run containers without managing servers.
•	AWS CloudWatch – monitor application logs.
•	Neon – host PostgreSQL.
•	HTTPS – secure communication.
We'll monitor AWS usage carefully because ECS and supporting infrastructure can incur charges. We won't deploy anything billable without checking its pricing first.
9. What we are intentionally NOT implementing
To keep this project achievable, we're not trying to reproduce every Uber feature.
These are outside our initial scope:
•	Actual payment gateway.
•	OTP and SMS verification.
•	In-app messaging.
•	Complex surge pricing.
•	Real-time navigation instructions.
•	Advanced driver matching algorithms.
•	Production-grade GPS tracking infrastructure.
We can list these as future enhancements.
Also, public OpenStreetMap, Nominatim and OSRM demo servers have usage restrictions. They are suitable for development and a controlled demonstration, not unrestricted production traffic. We'll respect attribution and usage policies.
10. Implementation roadmap
This is the order in which we'll actually develop the project.
Phase	Work	Deliverable
1	Flutter and Python setup	Working environment
2	FastAPI and Neon connection	Working backend
3	Authentication	Register and login APIs
4	Database design	Users, drivers and rides
5	Ride Service	Booking and fare APIs
6	Driver Service	Availability and acceptance
7	Flutter UI	Customer and driver screens
8	Map integration	Interactive map and routing
9	Integration	Complete ride-booking flow
10	Docker and AWS	Deployed application
11	Testing and documentation	Presentation-ready project
11. Current implementation status
Based on what we've actually completed in our conversation:
Project progress
Environment
Completed
•	Flutter SDK and emulator setup reported complete.
•	Python virtual environment created.
•	FastAPI and backend dependencies installed.
Backend foundation
Completed
•	FastAPI application running.
•	Swagger documentation working.
•	Neon PostgreSQL connected.
•	SQLAlchemy configured.
•	Users table created and verified.
Authentication
Implemented
•	Customer and driver registration and login APIs use Argon2 password hashing and JWT.
•	Ride quote, booking, history, cancellation, driver acceptance/rejection, trip status and ride locations are implemented.
•	The API Gateway forwards requests to independent FastAPI services.
•	Flutter includes role-based customer/driver dashboards, OSM maps, address search, OSRM routes, fare quotes and ride workflow screens.
Remaining development
Upcoming
•	End-to-end testing on a physical Android device.
•	AWS deployment and production configuration.
12. What should the final application demonstrate?
By the end of the project, a presenter should be able to:
1.	Open the application on an Android phone.
2.	Register as a customer and log in.
3.	Search for a pickup and destination on an interactive map.
4.	See the route, distance and estimated fare.
5.	Book a ride.
6.	Switch to the driver role or use a second device.
7.	Log in as a driver and accept the booking.
8.	Return to the customer interface and see the assigned driver.
9.	Simulate driver movement on the map.
10.	Complete the ride and view the booking history.
At the technical level, you should also be able to demonstrate the REST APIs, Swagger documentation, PostgreSQL tables, JWT authentication, independent microservices and AWS deployment.
The final objective is not just to make a nice-looking Flutter application. It is to build an end-to-end working system where the mobile frontend, backend services, database and cloud deployment all communicate correctly.
That's the project we're building.

## Run the application locally

1. Copy `backend\.env.example` to `backend\.env`, configure the Neon connection string, and set a long random shared JWT secret.
2. Start Auth, Ride, Driver, and API Gateway in separate terminals as described in [`backend/README.md`](./backend/README.md).
3. Run the Android app using [`frontend/README.md`](./frontend/README.md). For an Android emulator, the API gateway URL is `http://10.0.2.2:8000`.
4. Open gateway Swagger at `http://127.0.0.1:8000/docs`; each service exposes its own `/docs` on ports 8001–8003.

The local Docker Compose setup is in `docker-compose.yml`. It does not deploy to AWS. AWS resources are intentionally not provisioned without reviewing costs and getting explicit approval.

