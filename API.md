# APi

## description

接口请求，参考相关文档

## 规范

- 后端编程语言为nestjs
- request变量统一引入方式`import { request } from "@/apis/request";`，request为axios的实例

## 步骤

### 1 查看所有的接口定义

通过 http://localhost:8066/swagger 和 swagger地址http://localhost:8066/swagger-json

### 2 按照模块生成文件
如 fe端 /api/user/* 文件都在 fe/src/apis/user/index.ts文件
如 h5端 /api/user/* 文件都在 h5/src/apis/user/index.ts文件


#### 2.1 生成规则

函数名为：小驼峰，去掉"/" apiUserDelete 。
入参：参考swagger和api.json，注意参考zod json 转换成typescript类型
返回值：参考swagger和api.json，注意参考zod json 转换成typescript类型，直接将data作为返回的interface类型即可，注意命名规则：相比函数名在前面加I表示interface类型，Res表示为请求返回结果。需要export出去。
注意：只需要data的值即可，因为在拦截   
  器层直接返回res.data了 

如接口：`api/user/delete`生成的请求函数

```ts

export interface IApiUserDeleteRes {
   data: {
      message: string
   }
   code: number
}

export const apiUserDelete = (data: { id: number }): Promise<IApiUserDeleteRes> => {
  return request.post("/user/delete", data);
}
```

