#! /bin/bash

# ------------------------------------------------------------------
# Utilitary functions and common options shared by the scripts.
# - Display methods: info, warn, etc.
# - intialization methods.
# - helpers.
# ------------------------------------------------------------------

# Arguments without the common ones: -h, -v, etc.
[ -z "$REMAINING_ARGS" ] &&  export REMAINING_ARGS=""

# Services fetched from the arguments or by scanning the service directory.
SERVICES=""

# Flags
[ -z "$VERBOSE_FLAG" ] &&  export VERBOSE_FLAG=0
[ -z "$QUIET_FLAG" ] &&  export QUIET_FLAG=0
[ -z "$HELP_FLAG" ] &&  export HELP_FLAG=0
[ -z "$PURGE_FLAG" ] &&  export PURGE_FLAG=0
[ -z "$PURGE_FLAG_INITALIZED" ] &&  export PURGE_FLAG_INITALIZED=0
[ -z "$COMMONS_INITIALIZED_FLAG" ] &&  export COMMONS_INITIALIZED_FLAG=0

# Constants to format the outputs.
BOLD='\033[1;30m'
RED='\033[0;31m'
BOLD_RED='\033[1;31m'
GREEN='\033[0;32m'
BOLD_GREEN='\033[1;32m'
PURPLE='\033[0;35m'
BOLD_PURPLE='\033[1;35m'
GREY='\033[0;30m'
BOLD_GREY='\033[1;30m'
YELLOW='\033[0;33m'
BOLD_YELLOW='\033[1;33m'
NC='\033[0m'

# This string will contains the help message for the target script
USAGE_STRING=""

# Display functions - info, warning error and verbose messages (3 verbosity levels)
function info(){
    [ $QUIET_FLAG -eq 0 ] && echo -ne "${GREY}[${GREEN}INFO${GREY}]${NC} $*\n"
}

function warn(){
 echo -ne "${GREY}[${BOLD_PURPLE}WARNING${GREY}]${NC} $*\n"
}

function verbose (){
    [ $VERBOSE_FLAG -ge 1 ] && echo -ne "${GREY}[${YELLOW}VERBOSE:1${GREY}]${NC} $*\n"
    return 0;
}

function vverbose (){
    [ $VERBOSE_FLAG -ge 2 ] && echo -ne "${GREY}[${YELLOW}VERBOSE:2${GREY}]${NC} $*\n"
    return 0;
}

function vvverbose (){
    [ $VERBOSE_FLAG -ge 3 ] && echo -ne "${GREY}[${YELLOW}VERBOSE:3${GREY}]${NC} $*\n"
    return 0;
}

function err (){
    [ "$1" = "--no-exit" ] && { local -i no_exit=1; shift; } || local -i no_exit=0
    >&2 echo -ne "${GREY}[${BOLD_RED}ERROR${GREY}]${BOLD_RED} $*${NC}\n";
    [ $no_exit -ne 1 ] && exit 1
    return 0
}

# Used to initialize the common parts of help string.
function init_help(){
    USAGE_STRING="\n Usage: $1 [-v[v[v]] | --[v[v]]verbose ] [-q | --quiet] [-h | --help] $2\n\n"
}

function invalid_arg(){
    err "Invalid Argument: $1\n\n$USAGE_STRING"
}

# Initialization for the common options: help, secrets, verbose, etc.
function init_commons(){

    if [ "$COMMONS_INITIALIZED_FLAG" = "0" ]
    then

        local args=$*

        for arg in $args
        do

            case $arg in
                "--help" | "-h" | "-?")
                    HELP_FLAG=1
                    [ -n "$USAGE_STRING" ] && { echo -ne $USAGE_STRING; exit 0; }
                ;;
                 "--quiet" | "-q")
                    QUIET_FLAG=1
                 ;;
                 "--verbose" | "-v")
                    VERBOSE_FLAG=$[VERBOSE_FLAG+1]

                ;;
                 "--vverbose" | "-vv")
                    VERBOSE_FLAG=2
                ;;
                 "--vvverbose" | "-vvv")
                    VERBOSE_FLAG=3
                ;;
                *)
                    REMAINING_ARGS="$REMAINING_ARGS$arg "
                ;;
            esac

        done;
        init_secrets
        vverbose "init_commons executed (first call)"
        vvverbose "init_commons REMAINING_ARGS: $REMAINING_ARGS"
        export COMMONS_INITIALIZED_FLAG=1
    else
        vvverbose "init_commons already executed (skipping) RA $REMAINING_ARGS"
        vvverbose "init_commons REMAINING_ARGS: $REMAINING_ARGS"
    fi
}

# secrets initialization
function init_secrets(){
    info "SECRETS_INITIALIZED_FLAG $SECRETS_INITIALIZED_FLAG (init_secrets)"
    if [ "$SECRETS_INITIALIZED_FLAG" != "1" ]
    then
        info "Initializing secrets (init_secrets)"
        export SECRETS_INITIALIZED_FLAG=1
        local current_dir=$(pwd)
        while [ "$current_dir" != "/" ]; do
            vverbose "current_dir: $current_dir (init_secrets)"
            if [ -f "$current_dir/.secrets.env" ]; then
                info "Secrets found at $current_dir/.secrets.env (init_secrets)"
                info "Loading secrets from $current_dir/.secrets.env (init_secrets)"
                . $current_dir/.secrets.env
                return 0
            fi

            local base_dir=$(basename "$current_dir")
            if [ "$base_dir" = "srv-dev" ]; then
                err "No .secrets.env found in srv-dev or its subdirectories (init_secrets)"
            fi

            current_dir=$(dirname "$current_dir")
        done
        err "Secrets file .secrets.env not found in any parent directory download it from vaultwarden or create it manually from .secrets.env.example (init_secrets)"
    else  
      info "Secrets already initialized (init_secrets)"  
    fi
}

# Initialization for the purge flag.
function init_purge_flag(){
    if [  $PURGE_FLAG_INITALIZED -eq 0 ]
    then
        PURGE_FLAG_INITALIZED=1;
        local updated_remaining_args=""
        for arg in $REMAINING_ARGS
        do
            if [ $arg = "-p" -o "$arg" = "--purge" ]
            then
                PURGE_FLAG=1
                warn "Purge required, the data directory will be deleted"
            else
                 updated_remaining_args="$updated_remaining_args$arg "
            fi
        done
        REMAINING_ARGS=$updated_remaining_args
    fi
}

# Fetches the services by scanning the user args or the
# services' root directory.
# No parameter.
# Should be the las call of initialization functions based on user args (default case throw an error).
function init_services() {

    [ "$COMMONS_INITIALIZED_FLAG" = "0" ] && err "init_commons should be executed before init_services."

    local -i fetch_service_flag=0
    local -i cpt=0

    # Fetches the services from the command line argumants.
    for arg in $REMAINING_ARGS
    do

        case $arg in
            "--service" | "-s")

                fetch_service_flag=1
            ;;
            *)
                # Fetches a service
                if [ $fetch_service_flag -eq 1 ]
                then
                    local service=`basename $arg`
                    vverbose "Required service to bootstrap: $service"
                    local service_path=$SERVICES_ROOT/$service
                    vverbose "Required service path: $service_path"

                    # Checks that the directory corresponding to the service exists.
                    [ -d $service_path ] || err "Invalid service $service: directory not found $service_path"
                    SERVICES="$SERVICES$service "
                    cpt=$cpt+1
                else
                    invalid_arg $arg
                fi
            ;;
        esac
    done

    [ $cpt -gt 0 ] && vvverbose "Services found from arguments: $SERVICES"

    # Scans the services directory. Only the directories with their own scripts are services:
    # git does not delete untracked files, so a service removed from the repository may leave
    # an orphan directory (generated .env, data...) in an existing checkout.
    if [ -z "$SERVICES" ]
    then
        [ -d "$SERVICES_ROOT" ] || err "Unable to set the services: $SERVICES_ROOT not found"
        for service_path in "$SERVICES_ROOT"/*/
        do
            service=$(basename "$service_path")
            if [ -f "$service_path/scripts/$service-bootstrap.sh" ] || [ -f "$service_path/scripts/$service-clean.sh" ]
            then
                SERVICES="$SERVICES$service "
            else
                vverbose "Ignored directory without service scripts: $service_path"
            fi
        done
        SERVICES=$(echo $SERVICES)
        [ -z "$SERVICES" ] && err "Unable to set the services"
    fi

    vverbose "Services: $SERVICES"
}

# Checks the docker network and create it if required.
# This is done in the boostrap script because if done
# in the main docker-compose file, sometime docker try to
# use it before is actually created.
# No parameter.
function check_network(){

    [ -z "$AVENIRS_NETWORK" ] && err "AVENIRS_NETWORK unset (should be defined in srv-dev-env.sh)"
    vverbose "Using network $AVENIRS_NETWORK"

    if  docker network ls --format "{{.Name}}" | grep -q "^${AVENIRS_NETWORK}$"
    then
        verbose "Network $AVENIRS_NETWORK found"
    else
        verbose "Network $AVENIRS_NETWORK need to be created."
        docker network create "$AVENIRS_NETWORK" --driver bridge  \
            && info "Network $AVENIRS_NETWORK created" \
            || err "Unable to create network $AVENIRS_NETWORK"
    fi
}

OVERRIDE_FILE="docker-compose.override.yml"

# Function to remove the docker-compose.override.yml file
function remove_override_file() {
    if [ -f "$OVERRIDE_FILE" ]; then
        verbose "Removing docker-compose.override.yml..."
        rm "$OVERRIDE_FILE"
    else
        vverbose "docker-compose.override.yml does not exist. Nothing to remove."
    fi
}


