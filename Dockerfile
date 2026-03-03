FROM python:3.10-slim

# Step 1. Upgrade image to latest version
RUN apt-get update && apt-get -yq upgrade

# Step 2. Install necessery libraries
RUN apt-get -yq install git

# Step 3. Copy & Install requirements
COPY requirements.txt requirements.txt

ARG GITHUB_TOKEN
RUN git config --global url."https://oauth2:${GITHUB_TOKEN}@github.com/".insteadOf "ssh://git@github.com/"

RUN pip3 install -r requirements.txt

# dir for Snowflake cache and permissions for user/group 1000
RUN mkdir -p /.cache/snowflake
RUN chown 1000:1000 /.cache/snowflake

# Step 4. Copy execution files
COPY src /srv/app/.

WORKDIR /srv/app

# For local testing
#ENTRYPOINT ["python", "main.py"]
