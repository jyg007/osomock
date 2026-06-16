# OSO MOCKER

This program will help to move your plugin from binaries to pod phase2 of oso onboarding.
As prerequisites, you need to be able to run your osoplugin as standalone binaries and be able to build an OSO plugin container.

Please follow instructions on how you can use oso mocker

## 1 Prepare the pod description file for frontend plugin

Frontend is always started first.

In template directory, you can find a skeleton `podman-play-frontend.yml.template`

- Copy this template in `front` diretory and update it.  Container images can be stored in a registry or as local image that you build.

- Issue the command (once) to create local pod network for frontend and backend
`make  network`


## 2 Generate OSO config map for frontend

Issue the command
`make front/cm-front.yaml`

The oso certificates will be created in `osocerts` directory

If your plugin parameters are defined using environement variables that are to be speficied in future HPVS contract, you can update the Makefile 
and add these variable in `$(LOCAL_PLAY_BACK)/cm-front.yaml` statement.  Add a line as in the following statement:

```
                'data:' \
                '  myconfig: "myvalue"' \
```

## 3 Startup your frontend plugin pod

Issue the command
`make front-up`

logs are automatically displayed.

Use another terminal to stop it by issuing the command `make front-down`

## 4 Test your frontend

You can use the shell `osotester` program to test your status call and your download implementation.  
Open a terminal and issue the following command:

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
2. Check for `1)` for receiving message from your custody

If sucessful, you can test your backend plugin

## 5 Test your backend plugin

1. Copy the template `template/podman-play-backend.yml.template` into the `back` directory
2. Add your config/plugin files if necessary in the back directory and define them as volume and mount them in the containers
3. Consider using a data disk and use your `back/data` directory or another directory.  Make just HostPath is properly defined in your play file.
4. Consider listening on port 4001 to avoid conflict with frontend (to be modify for phase3 in HPVS) as both are connected by osotester on localhost
5. Consider adding crypto card access to the right container working with HSM

For the container:
```
      volumeMounts:
        - mountPath: /dev/z90crypt
          name: crypto-device
```

For the pod:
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

As for frontend, customize Makefile to add your own environment vairables expected to be define in future HPVS contract.

8. Use osotester

Test backend status
Test frontend download + backend upload + download

You can now implement frontend upload.

## 6. When you complete flow is tested

`osotester.py` is a program that automates the flow (automated iteration).

