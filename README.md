# OSO MOCKER

This program is to be used for phase2 of oso onboarding.

Follow instructions on how to use it:

## 1 Prepare the pod description file for frontend plugin

In template directory, you can find a skeleton `podman-play-frontend.yml.template`

- Copy this template in `front` diretory and update it.  Container images can be stored in a registry or as local image that you build.

- Issue the command (once) to create local pod network for frontend and bakcend
`make  network`


## 2 Generate OSO config map for frontend

Issue the command
`make front/cm-front.yaml`

The oso certificates will be created in `osocerts` directory

## 3 Startup your pod

Issue the command
`make front-up`

You can stop it using another terminal and issuing the command `make front-down`


## 4 Test your frontend

Either use `osotester`

```
./osotester

Choose an option:
f) front plugin status
b) back plugin status
1) FRONT - RETRIEVE tx for preconfirmation queue
2) ITERATION - INPUT BRIDGE upload
3) ITERATION - OUTPUT BRIDGE download
4) FRONT - UPLOAD tx from postconfirmation queue
0) Exit
> 
```

1. Check `f)` for status message
2. Check for `f)` for receiving message from your custody

If sucessful, you can test your backend plugin

## 5 Test your backend plugin

1. Copy the template `template/podman-play-backend.yml.template` into back directory
2. Add config file if necessary and define them as volume and mount them in the containers
3. Consider using a data disk and your back/data directory
4. Consider listening on port 4001 to avoid conflicr with frontend (to be modify for phase3 in HPVS)
5. Consider add crypto card access to the right container
```
      volumeMounts:
        - mountPath: /dev/z90crypt
          name: crypto-device
```
```
  volumes:
    - name: crypto-device
      hostPath:
        path: /dev/z90crypt
        type: CharDevice
```
6. If using SELinux, be carful to enable the following on file and directories

```
chcon -Rt container_file_t ./data

chcon -Rt container_file_t ./nginx/nginx.conf
```
7. Start the backend using

`make back/cm-back.yml` to create config map
`make back-up`

8. Use osotester

Test backend status
Test frontend download + backend upload + download

You can now implement frontend upload.

## 6. When you complete flow is implemented

`osotester.py` is a program that automates the flow (automated iteration).

