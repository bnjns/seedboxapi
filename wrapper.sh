#!/bin/sh

if [ "x$DEBUG" != "x" ]
then
	set -x
fi

# The directory to store the two state files - /config is a docker standard
CACHEFILE=/tmp/MAM.ip
COOKIEFILE=/config/MAM.cookies

if [ "x$interval" == "x" ]
then
	echo Running with default interval of 1 minute
	SLEEPTIME=60
else
	if [ "$interval" -lt "1" ]
	then
		echo Cannot set interval to less than 1 minute
		echo "  => Running with default interval of 60 seconds"
		SLEEPTIME=60
	else
		echo Running with an interval of $interval minute\(s\)
		SLEEPTIME=`expr $interval \* 60`
	fi
fi

has_session() {
	grep -q mam_id ${COOKIEFILE} 2>/dev/null
}

if ! has_session && [ "x$mam_id" == "x" ]
then
	echo no mam_id, and no existing session.
	exit 1
fi

OLDIP=`cat $CACHEFILE 2>/dev/null`

while [ $PPID -ne 1 ]
do
	OLDIP=`cat $CACHEFILE 2>/dev/null`

	NEWIP=`curl -s -4 https://ip.me/ | md5sum - | awk '{print $1}'`
	if [ "x$DEBUG" != "x" ]
	then
		echo Current IP:  `curl -s -4 https://ip.me/`
	fi
	
	# Check to see if the IP address has changed
	if [ "${OLDIP}" != "${NEWIP}" ]
	then
  		echo New IP detected
		if has_session
		then
			curl -s -b $COOKIEFILE -c $COOKIEFILE https://t.myanonamouse.net/json/dynamicSeedbox.php > /tmp/MAM.output
		else
			echo No existing session, creating new cookie file using mam_id from environment
			curl -s -b mam_id=${mam_id} -c $COOKIEFILE https://t.myanonamouse.net/json/dynamicSeedbox.php > /tmp/MAM.output
		fi
		echo Response:  \"`cat /tmp/MAM.output`\"

  		# If that command worked, and we therefore got the success message
  		# from MAM, update the CACHEFILE for the next execution
		if grep -q '"Success":true' /tmp/MAM.output
		then
			echo $NEWIP > $CACHEFILE
			has_session || echo Command successful, but failed to create cookie file.
		else
			echo Update failed - retrying in $SLEEPTIME seconds
		fi
	else
		echo "No IP change detected: `date`"
	fi
	sleep $SLEEPTIME

	# Empty the IP file if it has not been rotated for more than 30 days, this will enforce session freshness.
	find $CACHEFILE -mtime +30 -delete 2>/dev/null
done
