Shiny PhenoFlight application for displaying actual AOP flight-year and long-term mean peak greenness from MODIS EVI for NEON sites; for displaying PhenoCam images of vegetation condition during AOP flights; and 
	displaying flight boundaries and cloud conditions present during AOP data acquisitions.
	Code supporting PhenoFlight app:
	- **app** folder: PhenoFlight application and dockerfile to create container running shiny server.
	- **jobs** folder: R script run as scheduled job to update PostgreSQL database and dockerfile to create container from which job is run.
	
Branches:
 - main: PR protected; commit via PR triggers GCP prod container build (https://phenoflight.gcp.neoninternal.org)
 - nonprod: PR protected; commit via PR triggers GCP nonprod container build (https://phenoflight-nonprod.gcp.neoninternal.org)
 - other: variously named branches for development and testing, no GCP containers associated.

Packages:
 - List of required packages in DESCRIPTION file used to build docker container.
 
 POCC: John Musinsky (jmusinsky@battelleecology.org)